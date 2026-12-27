package Questive::Site::Import {

  # ABSTRACT: Generate the tutorial and example pages from questive-tools/questive

  use strict;
  use warnings;
  use 5.036;
  use Archive::Zip ();
  use File::Find ();
  use JSON::MaybeXS ();
  use Markdown::Perl;
  use Mojo::DOM58;
  use POSIX ();
  use Path::Tiny qw( path );
  use Template;

  use constant GITHUB   => 'https://github.com/questive-tools/questive';
  use constant RAW      => 'https://raw.githubusercontent.com/questive-tools/questive';
  use constant SECTIONS => qw( tutorial examples );
  use constant OUTPUT   => ( SECTIONS, 'qvc', 'import.json' );
  # what every compiled game has; a big one could have more volumes, to VOL.15
  use constant AGI      => qw( LOGDIR OBJECT PICDIR SNDDIR VIEWDIR VOL.0 WORDS.TOK );

  # root: this website's checkout
  # repo: a git checkout (or bare clone) of questive-tools/questive
  # ref:  the tag, branch or commit to import
  # qvc:  a compiler to trust to be the one for ref, which is otherwise built
  #       with cargo from the source being imported
  # qvc_wasm: the same for the compiler for web pages, for tests
  sub new ($class, %args)
  {
    my $self = bless {
      root => path($args{root} // '.')->absolute,
      repo => path($args{repo})->absolute,
      qvc  => $args{qvc},
      qvc_wasm => $args{qvc_wasm},
    }, $class;
    $self->{docs} = $self->{root}->child('docs');
    $self->_resolve_ref($args{ref} // 'HEAD');
    $self;
  }

  sub commit ($self) { $self->{commit} }
  sub tag    ($self) { $self->{tag}    }

  # Generate, validate, and only then replace the published pages.
  sub import_site ($self)
  {
    my $stage = $self->_generate;
    $self->_publish($stage);
  }

  # Generate and validate, and return the paths which differ from the
  # published pages.
  sub compare ($self)
  {
    # Only the same Rust gives the same bytes, so say that rather than differ.
    my $manifest = $self->{docs}->child('import.json');
    if(!defined $self->{qvc_wasm} && -f $manifest)
    {
      my $was = JSON::MaybeXS::decode_json($manifest->slurp_raw)->{qvc}->{rust} // '';
      my $rust = $self->_rust;
      die "docs/qvc was built with Rust $was, and this is $rust: try RUSTUP_TOOLCHAIN=$was\n" if $was && $was ne $rust;
    }
    my $stage = $self->_generate;
    my %new = _files($stage, OUTPUT);
    my %old = _files($self->{docs}, OUTPUT);
    my %all = (%new, %old);
    grep {
      !$new{$_} || !$old{$_} || $new{$_}->slurp_raw ne $old{$_}->slurp_raw
    } sort keys %all;
  }

  # Check every local link, image and anchor in the HTML files of a site,
  # given as a hash reference of path in the site to file.  Returns a list of
  # problems.
  sub check_links ($class, $files)
  {
    my(%ids, @problems);

    my $ids = sub ($name) {
      $ids{$name} //= do {
        my %found;
        Mojo::DOM58->new($files->{$name}->slurp_utf8)->find('[id]')->each(sub ($e, $) {
          push @problems, "$name: duplicate id $e->{id}" if $found{$e->{id}}++;
        });
        \%found;
      };
    };

    foreach my $name (grep { /\.html$/ } sort keys %$files)
    {
      $ids->($name);
      my $dom = Mojo::DOM58->new($files->{$name}->slurp_utf8);
      foreach my $e ($dom->find('[href], [src]')->each)
      {
        my $url = $e->attr('href') // $e->attr('src');
        next if $url =~ m{^(?:[a-z][a-z0-9+.-]*:|//)}i;
        my($path, $fragment) = $url =~ /^([^#?]*)(?:\?[^#]*)?(?:#(.*))?$/;
        my $target = $name;
        if($path ne '')
        {
          my $full = $path =~ m{^/} ? $path : path("/$name")->parent->stringify . "/$path";
          my $clean = _clean(_unescape($full));
          ($target) = grep { $files->{$_} } $clean, $clean eq '' ? 'index.html' : "$clean/index.html" if defined $clean;
          if(!defined $clean || !defined $target)
          {
            push @problems, "$name: broken link $url";
            next;
          }
        }
        if(defined $fragment && $fragment ne '' && !$ids->($target)->{_unescape($fragment)})
        {
          push @problems, "$name: no such anchor $url";
        }
      }
    }

    @problems;
  }

  # The files of the site in $docs, as check_links wants them.  With $stage,
  # the site as it would be once the generated pages there are published.
  sub site_files ($class, $docs, $stage=undef)
  {
    my %files = _files($docs, '.');
    if(defined $stage)
    {
      my %old = _files($docs, OUTPUT);
      delete @files{keys %old};
      %files = (%files, _files($stage, OUTPUT));
    }
    \%files;
  }

  sub _resolve_ref ($self, $ref)
  {
    foreach my $try ($ref, "origin/$ref")
    {
      my $commit = eval { $self->_git('rev-parse', '--verify', '--quiet', '--end-of-options', $try . '^{commit}') };
      next unless $commit;
      $self->{commit} = $commit;
      $self->{tag} = $ref if eval { $self->_git('rev-parse', '--verify', '--quiet', "refs/tags/$ref") };
      return;
    }
    die "no such ref $ref in $self->{repo}\n";
  }

  sub _git ($self, @args)
  {
    # zip timestamps are in local time, so fix the zone
    local $ENV{TZ} = 'UTC';
    open my $fh, '-|', 'git', '-C', "$self->{repo}", @args or die "unable to run git: $!\n";
    my $out = do { local $/; <$fh> } // '';
    close $fh or die "git $args[0] failed\n";
    chomp $out;
    $out;
  }

  # What git calls the imported version: used in URLs and shown to readers.
  sub _version ($self) { $self->{tag} // $self->{commit} }

  sub _generate ($self)
  {
    my $work = $self->{work} = Path::Tiny->tempdir('.import-XXXXXXXX', DIR => "$self->{root}");
    my $src  = $self->{src}   = $work->child('src');
    my $out  = $self->{out}   = $work->child('docs');
    $_->mkpath for $src, $out;

    my $tar = $work->child('src.tar');
    $self->_git('archive', '--format=tar', '-o', "$tar", $self->{commit});
    system('tar', '-xf', "$tar", '-C', "$src") == 0 or die "unable to extract $tar\n";

    $self->_discover;
    $self->_copy_files;
    $self->_build_game($_) for $self->_games;
    $self->_write_web_compiler;

    # The Markdown is all written first, and then the pages are made from it.
    $self->_write_game_markdown($_) for $self->_games;
    $self->_write_extra_markdown($_) for $self->_games;
    $self->_write_tutorial_markdown;
    $self->_write_examples_markdown;
    $self->_write_game_page($_) for $self->_games;
    $self->_write_extra_pages($_) for $self->_games;
    $self->_write_tutorial_page;
    $self->_write_examples_page;

    $self->_write_manifest;
    $self->_validate;

    $out;
  }

  sub _games ($self) { map { $self->{games}->{$_}->@* } SECTIONS }

  sub _discover ($self)
  {
    foreach my $section (SECTIONS)
    {
      my $dir = $self->{src}->child('docs', $section);
      my @games;
      foreach my $child (-d $dir ? sort $dir->children : ())
      {
        next unless -d $child;
        my $name = $child->basename;
        die "docs/$section/$name has no README.md\n" unless -f $child->child('README.md');
        my $markdown = $self->_import_markdown("docs/$section/$name/README.md");
        my $dom = _render($markdown);
        my $h1 = $dom->at('h1') // die "docs/$section/$name/README.md has no title\n";
        my %game = (
          section => $section,
          name    => $name,
          path    => "$section/$name",
          url     => "/$section/$name/",
          title   => $h1->all_text,
          markdown => $markdown,
          files   => [ sort keys { _files($child, '.') }->%* ],
        );
        # Other Markdown, such as a walkthrough, has pages of its own.
        $game{pages} = [ grep { /\.md$/ && !m{(?:^|/)README\.md$} } $game{files}->@* ];
        my $p = $dom->at('p');
        $game{about} = $p ? $p->all_text : '';
        $game{shown} = { map { $_->all_text => 1 } $dom->find('pre.sh_questive')->each };
        # As in upstream's CI, the sources at the top level are the ones to
        # compile, and any others are imported by them.
        $game{main} = [ grep { m{^[^/]+\.qv$} } $game{files}->@* ];
        die "docs/$game{path} has no .qv file at its top level to compile\n" unless $game{main}->@*;
        push @games, \%game;
      }
      die "no games in docs/$section at @{[ $self->_version ]}\n" unless @games;
      $self->{games}->{$section} = \@games;
    }

    # The upstream index decides the order of the chapters.
    $self->{tutorial_markdown} = $self->_import_markdown('docs/tutorial/README.md');
    my $index = _render($self->{tutorial_markdown});
    my %chapter = map { $_->{url} => $_ } $self->{games}->{tutorial}->@*;
    my(@order, %seen);
    foreach my $a ($index->find('a[href]')->each)
    {
      my $game = $chapter{$a->{href}} or next;
      push @order, $game unless $seen{$a->{href}}++;
    }
    if(my @missing = grep { !$seen{$_} } sort keys %chapter)
    {
      die "chapters missing from docs/tutorial/README.md: @missing\n";
    }
    $self->{games}->{tutorial} = \@order;
    foreach my $i (0..$#order)
    {
      $order[$i]->{prev} = $order[$i-1] if $i > 0;
      $order[$i]->{next} = $order[$i+1] if $i < $#order;
    }

    $self->{games}->{examples} = [
      sort { fc $a->{title} cmp fc $b->{title} || $a->{name} cmp $b->{name} }
      $self->{games}->{examples}->@*
    ];

    $self->_find_shared;
  }

  # Games use each other's art and scripts by relative path.  Any game which
  # another's source or scripts refer to goes in its download.
  sub _find_shared ($self)
  {
    my %direct = map { $_->{path} => [ $self->_references($_) ] } $self->_games;
    foreach my $game ($self->_games)
    {
      my %seen = ($game->{path} => 1);
      my @todo = $direct{$game->{path}}->@*;
      while(defined(my $path = shift @todo))
      {
        push @todo, $direct{$path}->@* unless $seen{$path}++;
      }
      delete $seen{$game->{path}};
      $game->{shared} = [ grep { $seen{$_->{path}} } $self->_games ];
    }
  }

  # The paths, such as examples/the-squall, of the games whose files this one
  # refers to directly, which can include itself.
  sub _references ($self, $game)
  {
    my %known = map { $_->{path} => 1 } $self->_games;
    my $owner = sub ($path) {
      my($name) = $path =~ m{^docs/([^/]+/[^/]+)(?:/|$)};
      defined $name && $known{$name} ? $name : undef;
    };

    my %found;
    foreach my $file ($game->{files}->@*)
    {
      my $dir = path("docs/$game->{path}/$file")->parent->stringify;
      if($file =~ /\.qv$/)
      {
        my $source = $self->_source($game, $file) =~ s{^\s*//.*$}{}mgr;
        while($source =~ /\b(?:file|directory)\s*=\s*"([^"]*)"/g)
        {
          my $resource = $1;
          my $path = _clean("$dir/$resource");
          die "docs/$game->{path}/$file: missing resource $resource\n"
            unless defined $path && -e $self->{src}->child($path);
          my $name = $owner->($path)
            // die "docs/$game->{path}/$file: resource $resource is not in a tutorial chapter or example\n";
          $found{$name} = 1;
        }
      }
      elsif($file =~ /\.py$/)
      {
        # Scripts build paths from strings, as in
        # HERE.parents[1] / "the-stowaway" / "art" / "frames.py".  The nearest
        # directory above the script which has that path is the one meant.
        my $string = qr/"[^"\n]+"|'[^'\n]+'/;
        my $source = $self->_source($game, $file);
        while($source =~ m{($string(?:\s*/\s*$string)*)}g)
        {
          my $relative = join '/', map { substr $_, 1, -1 } $1 =~ /$string/g;
          for(my $base = $dir; $base ne '.'; $base = path($base)->parent->stringify)
          {
            my $path = _clean("$base/$relative");
            next unless defined $path && -e $self->{src}->child($path);
            my $name = $owner->($path);
            $found{$name} = 1 if defined $name;
            last;
          }
        }
      }
    }
    sort keys %found;
  }

  sub _source ($self, $game, $file)
  {
    $self->{src}->child('docs', $game->{path}, $file)->slurp_utf8;
  }

  sub _convert ($markdown)
  {
    Mojo::DOM58->new(Markdown::Perl->new( mode => 'github' )->convert($markdown));
  }

  # A Markdown file from the source tree, with links which work on the website.
  # Only inline links are rewritten, so check that they were all found.
  sub _import_markdown ($self, $file)
  {
    my $old = $self->{src}->child($file)->slurp_utf8;
    my $new = $old =~ s{
        (?<code> ^[ ]*(?<fence>```+|~~~+) .*? ^[ ]*\g{fence} | (?<!`)(?<tick>`+)(?!`) .+? (?<!`)\g{tick}(?!`) )
      | (?<before> (?<image> !\[[^\[\]]* )? \]\( ) (?<url> [^()\s]+ )
    }{ $+{code} // do {
      my($before, $image, $url) = @+{qw( before image url )};
      $before . $self->_rewrite($file, $url, defined $image);
    } }gemsxr;
    my $links = sub ($markdown) {
      map { defined $_->{href} ? [ $_->{href}, 0 ] : [ $_->{src}, 1 ] } _convert($markdown)->find('a[href], img[src]')->each;
    };
    my @want = map { $self->_rewrite($file, @$_) } $links->($old);
    my @have = map { $_->[0] } $links->($new);
    die "$file: only inline links can be rewritten in Markdown\n" unless join("\n", @have) eq join("\n", @want);
    $new;
  }

  # Render Markdown as HTML, with anchors like GitHub's.
  sub _render ($markdown)
  {
    my $dom = _convert($markdown);

    my %count;
    foreach my $h ($dom->find('h1, h2, h3, h4, h5, h6')->each)
    {
      my $id = lc $h->all_text;
      $id =~ s/^\s+|\s+$//g;
      $id =~ s/[^\w\- ]//g;
      $id =~ s/ /-/g;
      my $n = $count{$id}++;
      $h->attr(id => $n ? "$id-$n" : $id);
    }

    $_->wrap('<div class="qv-table"></div>') for $dom->find('table')->each;

    # Upstream labels Questive source as text, like compiler output.
    foreach my $code ($dom->find('pre > code')->each)
    {
      my $text = $code->all_text;
      my $class = $code->attr('class') // '';
      next unless $class eq 'language-questive'
        || ($class eq 'language-text' && $text !~ /^\s*-->/m && $text =~ /[;{}]\s*$/m);
      $code->parent->replace('<pre class="sh_questive">' . _escape($text) . '</pre>');
    }

    $dom;
  }

  sub _rewrite ($self, $file, $url, $image=0)
  {
    return $url if $url =~ m{^(?:[a-z][a-z0-9+.-]*:|//|#)}i;
    my($link, $fragment) = $url =~ /^([^#]*)(#.*)?$/;
    $fragment //= '';
    my $path = _clean(path($file)->parent->stringify . '/' . _unescape($link));
    my $target = defined $path ? $self->{src}->child($path) : undef;
    die "$file: broken link $url\n" unless defined $target && -e $target;

    if($path =~ m{^docs/((?:tutorial|examples)(?:/.*)?)$})
    {
      my $local = $1 =~ s{(?:^|/)README\.md$}{}r;
      # sections and games have pages; other directories do not
      return "/$local/$fragment" if $local =~ m{^[^/]+(?:/[^/]+)?$} && -d $self->{src}->child('docs', $local);
      # any other Markdown has a page beside it
      return '/' . ($local =~ s/\.md$/.html/r) . $fragment if -f $target;
    }

    return join('/', RAW, $self->_version, $path) if $image;
    join('/', GITHUB, (-d $target ? 'tree' : 'blob'), $self->_version, $path) . $fragment;
  }

  # The site has the same layout as the source tree, except that each
  # README.md is an index.md, and the index.html made from it.  Other Markdown
  # keeps its name, and is written with its page.
  sub _copy_files ($self)
  {
    my %page = map { my $game = $_; map { ("$game->{path}/$_" => 1) } $game->{pages}->@* } $self->_games;
    foreach my $section (SECTIONS)
    {
      my %files = _files($self->{src}->child('docs', $section), '.');
      foreach my $name (sort keys %files)
      {
        next if $name =~ m{(?:^|/)README\.md$} || $page{"$section/$name"};
        my $dest = $self->{out}->child($section, $name);
        $dest->parent->mkpath;
        $files{$name}->copy($dest);
      }
    }
  }

  # The downloads of a game
  sub _build_game ($self, $game)
  {
    my $dir = $self->{out}->child($game->{path});
    $dir->mkpath;

    my $prefix = "questive-$game->{name}";
    $game->{download} = "$prefix.zip";
    my $zip = $dir->child($game->{download});
    die "docs/$game->{path} already has $game->{download}\n" if -e $zip;
    # Stored rather than deflated, so that the bytes do not depend on zlib.
    $self->_git(
      'archive', '--format=zip', '-0', "--prefix=$prefix/", '-o', "$zip", $self->{commit}, '--',
      (grep { -f $self->{src}->child($_) } 'LICENSE', 'docs/tutorial/qv.toml'),
      map { "docs/$_->{path}" } $game, $game->{shared}->@*,
    );

    $self->_compile($game);

  }

  # The files of a game which are published as they are
  sub _published_files ($game)
  {
    my %page = map { $_ => 1 } 'README.md', $game->{pages}->@*;
    grep { !$page{$_} } $game->{files}->@*;
  }

  sub _write_game_markdown ($self, $game)
  {
    my @unshown = map {
      my $text = $self->_source($game, $_);
      # longer than any in the source
      my($ticks) = sort { length $b <=> length $a } '``', $text =~ /(`+)/g;
      { name => $_, text => $text, fence => "$ticks`" };
    } grep { /\.qv$/ && !$game->{shown}->{$self->_source($game, $_)} } $game->{files}->@*;

    my @files = _published_files($game);
    $self->_write_markdown($game->{path}, 'game.md.tt', {
      game     => $game,
      content  => $game->{markdown},
      unshown  => \@unshown,
      files    => [ grep { !/\.png$/i } @files ],
      frames   => [ grep {  /\.png$/i } @files ],
    });
  }

  sub _write_extra_markdown ($self, $game)
  {
    foreach my $name ($game->{pages}->@*)
    {
      my $file = "docs/$game->{path}/$name";
      $self->_write_markdown($game->{path}, 'games.md.tt', {
        content  => $self->_import_markdown($file),
        upstream => join('/', GITHUB, 'blob', $self->_version, $file),
      }, $name);
    }
  }

  sub _write_tutorial_markdown ($self)
  {
    # A reader of the website may not have a checkout to install from.
    my $how = $self->_process('install.md.tt', {});
    my $markdown = $self->{tutorial_markdown};
    $markdown =~ s{(?:(?:^(?!\#)[^\n]+\n)+\n)?^```\w*\ncargo install\b[^\n]*--path \.[^\n]*\n```\n}{$how}m
      or die "docs/tutorial/README.md does not say how to install the compiler in a fenced block\n";
    $self->_write_markdown('tutorial', 'games.md.tt', { content => $markdown });
  }

  sub _write_examples_markdown ($self)
  {
    $self->_write_markdown('examples', 'examples.md.tt', { games => $self->{games}->{examples} });
  }

  # The parts of a page, from the Markdown which has been written for it.
  sub _read_markdown ($self, $path, $name='index.md')
  {
    my $dom = _render($self->{out}->child($path, $name)->slurp_utf8);
    my $h1 = $dom->at('h1') // die "$path/$name has no title\n";
    my %vars = ( title => _escape($h1->all_text), heading => $h1->content, heading_id => $h1->{id} );
    $h1->remove;
    # source.md.tt is at the end
    $dom->find('p')->last->attr(class => 'qv-source');
    ($dom, %vars);
  }

  sub _write_game_page ($self, $game)
  {
    my($dom, %vars) = $self->_read_markdown($game->{path});

    # These are the last ones, as the game's own text is before them.
    my $install = $dom->find('h2')->grep(sub { $_->all_text eq 'Install the compiler' })->last;
    $install->attr(id => 'install-qvc');
    my $files = $dom->find('h2')->grep(sub { $_->all_text eq 'Project files' })->last;
    foreach my $a ($files->following->map(sub { $_->find('a[href^="/"]')->each })->each)
    {
      $a->attr(download => undef) unless $a->{href} =~ m{/$} || $a->at('img');
    }
    foreach my $p ($files->following('p')->grep(sub { $_->at('a > img') })->each)
    {
      $p->tag('div')->attr(class => 'qv-frames');
    }

    $self->_page("$game->{path}/index.html", 'game.html.tt', {
      %vars,
      game       => $game,
      content    => $dom->to_string,
      upstream   => join('/', GITHUB, 'tree', $self->_version, 'docs', $game->{path}),
      install_id => $install->{id},
      files_id   => $files->{id},
    });
  }

  sub _write_extra_pages ($self, $game)
  {
    foreach my $name ($game->{pages}->@*)
    {
      my($dom, %vars) = $self->_read_markdown($game->{path}, $name);
      $self->_page("$game->{path}/" . ($name =~ s/\.md$/.html/r), 'games.html.tt', { %vars, content => $dom->to_string });
    }
  }

  sub _write_tutorial_page ($self)
  {
    my($dom, %vars) = $self->_read_markdown('tutorial');
    my $first = $self->{games}->{tutorial}->[0]->{url};

    # The chapter table becomes a list, which also fits on a phone.
    my $table = $dom->find('div.qv-table')->first(sub { $_->at(qq{a[href="$first"]}) })
      // die "docs/tutorial/README.md has no chapter table\n";
    my @heads = map { $_->all_text } $table->find('th')->each;
    my %cells;
    foreach my $row ($table->find('tbody tr')->each)
    {
      my @cells = $row->find('td')->each;
      my $a = $cells[0] && $cells[0]->at('a[href]') or next;
      $cells{$a->{href}} = join '. ', map { _escape($heads[$_]) . ': ' . $cells[$_]->content } 1..$#cells;
    }

    my $n = 0;
    my $list = join '', map {
      $n++;
      my $title = _escape($_->{title} =~ s/^$n\.\s+//r);
      my $about = $cells{$_->{url}} // die "docs/tutorial/README.md has no table row for $_->{name}\n";
      qq{<li><a href="$_->{url}">$title</a><div>$about</div></li>\n};
    } $self->{games}->{tutorial}->@*;
    $table->replace(qq{<ol class="qv-games">\n$list</ol>\n});

    $self->_page('tutorial/index.html', 'games.html.tt', { %vars, content => $dom->to_string });
  }

  sub _write_examples_page ($self)
  {
    my($dom, %vars) = $self->_read_markdown('examples');
    my $list = $dom->at('ul');
    $list->attr(class => 'qv-games');
    # each is a link, and then what the example is about
    foreach my $item ($list->children('li')->each)
    {
      my $a = $item->at('a')->to_string;
      my $about = $item->content =~ s/^\s*\Q$a\E(?::\s*)?//r;
      $item->content($a . ($about =~ /\S/ ? "<div>$about</div>" : ''));
    }
    $self->_page('examples/index.html', 'games.html.tt', { %vars, content => $dom->to_string });
  }

  sub _write_manifest ($self)
  {
    my %manifest = (
      repository => GITHUB,
      commit     => $self->{commit},
      tag        => $self->{tag},
      qvc        => { url => "/qvc/$self->{commit}/", rust => $self->_rust },
      map {
        $_ => [
          map {
            {
              title    => $_->{title},
              url      => $_->{url},
              download => $_->{url} . $_->{download},
              agi      => { games => $_->{agi}, download => $_->{url} . $_->{agi_download} },
              main     => $_->{main},
              files    => [ _published_files($_) ],
              shared   => [ map { $_->{url} } $_->{shared}->@* ],
            }
          } $self->{games}->{$_}->@*
        ]
      } SECTIONS,
    );
    $self->{out}->child('import.json')->spew_raw(
      JSON::MaybeXS->new( utf8 => 1, canonical => 1, pretty => 1 )->encode(\%manifest)
    );
  }

  sub _process ($self, $template, $vars, %options)
  {
    my $tt = Template->new(
      INCLUDE_PATH => [ $self->{root}->child('templates')->stringify ],
      ENCODING     => 'utf8',
      FILTERS      => { markdown => \&_escape_markdown },
      %options,
    );
    my $html = '';
    $tt->process($template, {
      source => {
        tag     => $self->{tag},
        # only version tags have downloads
        release => ($self->{tag} // '') =~ /^v([0-9]+\.[0-9]+\.[0-9]+)$/ ? $1 : undef,
        commit  => $self->{commit},
        url     => join('/', GITHUB, 'tree', $self->_version),
        repo    => GITHUB,
      },
      %$vars,
    }, \$html) || die $tt->error, "\n";
    $html;
  }

  sub _page ($self, $name, $template, $vars)
  {
    # Use the home page's footer links rather than fetching the list again,
    # so that importing needs no network and is reproducible.
    $self->{site_links} //= [
      map { { href => $_->{href}, name => $_->all_text } }
      Mojo::DOM58->new($self->{docs}->child('index.html')->slurp_utf8)->find('div.nx-footer a[href]')->each
    ];
    my($section) = $name =~ m{^([^/]+)/};
    my $html = $self->_process($template, {
      shjs  => 'https://shjs.wdlabs.com',
      hatch => 'https://hatch.wdlabs.com',
      site  => { links => $self->{site_links} },
      page  => $name,
      # the site's header has room for one short line
      h1    => qq{<a href="/$section/">\u$section</a>},
      %$vars,
    }, WRAPPER => 'wrapper.html.tt');
    my $file = $self->{out}->child($name);
    die "$name would overwrite an upstream file\n" if -e $file;
    $file->parent->mkpath;
    $file->spew_utf8($html);
  }

  # The Markdown of a page in the directory $path, which is its main one
  # unless it has another $name.
  sub _write_markdown ($self, $path, $template, $vars, $name='index.md')
  {
    my $file = $self->{out}->child($path, $name);
    die "$path/$name would overwrite an upstream file\n" if -e $file;
    $file->parent->mkpath;
    $file->spew_utf8($self->_process($template, {
      upstream => join('/', GITHUB, 'tree', $self->_version, 'docs', $path),
      %$vars,
    }));
  }

  sub _validate ($self)
  {
    my @problems = __PACKAGE__->check_links(__PACKAGE__->site_files($self->{docs}, $self->{out}));
    die join("\n", 'validation failed:', @problems), "\n" if @problems;
  }

  # The compiler, built from the source being imported unless one was given.
  # A given one is trusted: qvc only knows its package version, which many
  # commits share, so this check finds a mistake but cannot show that it was
  # built from this commit.
  sub _qvc ($self)
  {
    $self->{compiler} //= do {
      my $qvc = $self->{qvc};
      if(!defined $qvc)
      {
        my $target = $self->{work}->child('target');
        system('cargo', 'build', '--quiet', '--release', '--locked', '--bin', 'qvc',
          '--manifest-path', $self->{src}->child('Cargo.toml')->stringify, '--target-dir', "$target") == 0
          or die "unable to build qvc with cargo: install Rust, or use --qvc\n";
        $qvc = $target->child('release/qvc')->stringify;
      }
      my($want) = $self->{src}->child('Cargo.toml')->slurp_utf8 =~ /^version = "([^"]+)"/m;
      open my $fh, '-|', $qvc, '--version' or die "unable to run $qvc: $!\n";
      my $version = <$fh> // '';
      close $fh;
      chomp $version;
      die "$qvc is $version, but these games are for qvc $want\n" unless $version eq "qvc $want";
      $qvc;
    };
  }

  sub _rust ($self)
  {
    return 'none' if defined $self->{qvc_wasm};
    $self->{rust} //= do {
      my($version) = (`rustc --version` // '') =~ /^rustc (\S+)/ or die "unable to run rustc: install Rust\n";
      $version;
    };
  }

  # The compiler for web pages, for editing the games, with its licences.  The
  # bytes only depend on the source and the version of Rust.  They are in a
  # directory for the commit, as qvc.js and qvc.wasm have to be from the same
  # one, and a page or a cache may be older than the site.
  sub _write_web_compiler ($self)
  {
    my $web = $self->{src}->child('web');
    die "questive @{[ $self->_version ]} has no compiler for web pages\n" unless -f $web->child('qvc.js');
    my $wasm = $self->{qvc_wasm};
    if(!defined $wasm)
    {
      my $target = $self->{work}->child('target');
      my $cargo = $ENV{CARGO_HOME} // path('~/.cargo')->stringify;
      # Panic messages have paths in them.  With the rust-src component, those of
      # Rust's own source are local ones unless they are given their usual name.
      my($sysroot) = (`rustc --print sysroot` // '') =~ /^(.+)$/m or die "unable to find Rust's directory\n";
      my($hash) = (`rustc -vV` // '') =~ /^commit-hash: ([0-9a-f]+)$/m or die "unable to find Rust's commit\n";
      local $ENV{CARGO_ENCODED_RUSTFLAGS} = join "\x1f", map { "--remap-path-prefix=$_" }
        "$cargo=/cargo", "$self->{src}=/questive", "$sysroot/lib/rustlib/src/rust=/rustc/$hash";
      system('cargo', 'build', '--quiet', '--locked', '--package', 'questive-web', '--profile', 'web',
        '--target', 'wasm32-unknown-unknown',
        '--manifest-path', $self->{src}->child('Cargo.toml')->stringify, '--target-dir', "$target") == 0
        or die "unable to build the compiler for web pages: try rustup target add wasm32-unknown-unknown\n";
      $wasm = $target->child('wasm32-unknown-unknown/web/questive_web.wasm');
    }
    my $out = $self->{out}->child('qvc', $self->{commit});
    $out->mkpath;
    $out->child('qvc.wasm')->spew_raw(path($wasm)->slurp_raw);
    $out->child($_->basename)->spew_raw($_->slurp_raw)
      for $web->child('qvc.js'), map { $self->{src}->child($_) } qw( LICENSE THIRD-PARTY-NOTICES.txt );
  }

  # Compile a game from its download, unpacked on its own, so that a download
  # which cannot be built is never published.  The AGI files of squall.qv are
  # published in agi/squall, and all of a game's in one zip.  That has a
  # directory named after the zip, as many games have the same source name,
  # with the licence beside the directories of AGI files.
  sub _compile ($self, $game)
  {
    my $dir = $self->{work}->child('build', $game->{path});
    $dir->mkpath;
    my $out = $self->{out}->child($game->{path});
    system('unzip', '-q', $out->child($game->{download})->stringify, '-d', "$dir") == 0
      or die "$game->{path}: unable to unpack $game->{download}\n";
    die "docs/$game->{path} already has agi\n" if -e $out->child('agi');

    # Fixed times, zone and permissions, so that the bytes are always the same.
    local $ENV{TZ} = 'UTC';
    POSIX::tzset();
    $self->{time} //= $self->_git('show', '--no-patch', '--format=%ct', $self->{commit});
    my $zip = Archive::Zip->new;
    my $top = "questive-$game->{name}-agi";
    my $add = sub ($name, $content) {
      my $member = $zip->addString($content, "$top/$name");
      $member->desiredCompressionMethod(Archive::Zip::COMPRESSION_STORED());
      $member->setLastModFileDateTimeFromUnix($self->{time});
      $member->unixFileAttributes(0644);
    };
    my $license = $self->{src}->child('LICENSE');
    die "no LICENSE to include with the compiled games\n" unless -f $license;
    $add->('LICENSE', $license->slurp_raw);

    foreach my $main ($game->{main}->@*)
    {
      my $name = $main =~ s/\.qv$//r;
      my $agi = $out->child('agi', $name);
      $agi->parent->mkpath;
      system($self->_qvc, $dir->child("questive-$game->{name}", 'docs', $game->{path}, $main)->stringify, '-o', "$agi") == 0
        or die "$game->{path}: $main does not compile\n";
      my @files = _agi_files("$game->{path}: $main", $agi);
      $add->("$name/$_", $agi->child($_)->slurp_raw) for @files;
      push $game->{agi}->@*, { source => $main, url => "$game->{url}agi/$name/", files => \@files };
      $game->{agi}->[-1]->{save} = __PACKAGE__->save_name($game->{agi}->[-1]->{url});
    }

    $game->{agi_download} = "$top.zip";
    my $file = $out->child($game->{agi_download});
    die "docs/$game->{path} already has $game->{agi_download}\n" if -e $file;
    $zip->writeToFileNamed("$file") == Archive::Zip::AZ_OK() or die "unable to write $file\n";
  }

  # The name the browser player keeps a game's saves under, from the path of its
  # AGI files.  Readers lose their saves if this changes, and could load another
  # game's if two were the same, so it is reversible: / is __, and any other byte
  # which the player does not allow, or _ itself, is _ and two hex digits.
  # edit.js adds __edited, and the player allows 100 characters in all.
  sub save_name ($class, $url)
  {
    my $name = $url =~ s{^/|/$}{}gr;
    utf8::encode($name);
    $name =~ s{([^A-Za-z0-9-])}{ $1 eq '/' ? '__' : sprintf '_%02x', ord $1 }ge;
    die "$url is too long to name saves after\n" if length $name > 100 - length '__edited';
    $name;
  }

  # The names of the files in a compiled game, which must be all of the ones an
  # AGI game has and nothing else, such as an interpreter.
  sub _agi_files ($what, $dir)
  {
    my @found = -d $dir ? sort { $a cmp $b } map { $_->basename } $dir->children : ();
    my %found = map { $_ => 1 } @found;
    my %known = map { $_ => 1 } AGI, map { "VOL.$_" } 1..15;
    my @missing    = grep { !$found{$_} } AGI;
    my @unexpected = grep { !$known{$_} || -l $dir->child($_) || !-f $dir->child($_) } @found;
    die "$what compiled without @missing\n" if @missing;
    die "$what compiled to unexpected @unexpected\n" if @unexpected;
    @found;
  }

  sub _publish ($self, $stage)
  {
    my $docs = $self->{docs};
    if(!-f $docs->child('import.json') && (my @found = grep { -e $docs->child($_) } SECTIONS))
    {
      die "docs/$found[0] was not generated by this script, not replacing it\n";
    }

    my $old = $self->{work}->child('old');
    $old->mkpath;
    my @undo;
    my $ok = eval {
      foreach my $name (OUTPUT)
      {
        my($live, $new, $saved) = map { $_->child($name)->stringify } $docs, $stage, $old;
        if(-e $live)
        {
          rename $live, $saved or die "unable to move $live: $!\n";
          push @undo, [ $saved, $live ];
        }
        rename $new, $live or die "unable to move $new: $!\n";
        push @undo, [ $live, $new ];
      }
      1;
    };
    return if $ok;
    my $error = $@;
    foreach my $move (reverse @undo)
    {
      rename $move->[0], $move->[1] or warn "unable to restore $move->[1]: $!\n";
    }
    die $error;
  }

  # name => path for each file under the given names in $dir
  sub _files ($dir, @names)
  {
    my %files;
    foreach my $top (map { path($dir)->child($_) } @names)
    {
      next unless -e $top;
      File::Find::find({ no_chdir => 1, wanted => sub {
        my $file = path($_);
        $files{$file->relative($dir)->stringify} = $file if -f $file;
      }}, "$top");
    }
    %files;
  }

  # Resolve . and .. in a path, or undef if it leaves the root.
  sub _clean ($path)
  {
    my @parts;
    foreach my $part (split m{/}, $path)
    {
      next if $part eq '' || $part eq '.';
      if($part eq '..')
      {
        return undef unless @parts;
        pop @parts;
        next;
      }
      push @parts, $part;
    }
    join '/', @parts;
  }

  # An escaped slash is not a directory separator, so leave it alone.
  sub _unescape ($url) { $url =~ s/%(?!2F)([0-9A-Fa-f]{2})/chr hex $1/iegr }

  sub _escape ($text)
  {
    my %escape = ( '&' => '&amp;', '<' => '&lt;', '>' => '&gt;', '"' => '&quot;' );
    $text =~ s/([&<>"])/$escape{$1}/gr;
  }

  # Text as Markdown, on one line
  sub _escape_markdown ($text) { $text =~ s/\s+/ /gr =~ s/([\\`*_\[\]<>&])/\\$1/gr }

}

1;
