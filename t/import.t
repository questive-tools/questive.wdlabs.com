use Test2::V0;
use 5.036;
use lib 'lib';
use Archive::Zip;
use JSON::MaybeXS qw( decode_json );
use Path::Tiny qw( path );
use Mojo::DOM58;
use Questive::Site::Import;

delete local @ENV{grep { /^GIT_/ } keys %ENV};

my $tmp  = Path::Tiny->tempdir;
my $repo = $tmp->child('repo');
my $root = $tmp->child('site');

sub git (@args)
{
  system('git', '-C', "$repo", '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
         '-c', 'commit.gpgsign=false', '-c', 'tag.gpgsign=false', @args) == 0 or die "git @args failed";
}

sub put (%files)
{
  foreach my $name (keys %files)
  {
    my $file = $repo->child($name);
    # undef removes the file
    $file->remove, next unless defined $files{$name};
    $file->parent->mkpath;
    $file->spew_utf8($files{$name});
  }
}

# Stands in for the compiler: qvc SOURCE -o DIR
my $qvc = $tmp->child('qvc');
$qvc->spew_utf8(<<'EOF');
#!/bin/sh
if [ "$1" = --version ]; then echo "qvc 1.0.0"; exit; fi
if grep -q BROKEN "$1"; then exit 1; fi
mkdir "$3" && cp "$1" "$3/VOL.0"
for file in LOGDIR OBJECT PICDIR SNDDIR VIEWDIR WORDS.TOK; do : > "$3/$file"; done
if grep -q INCOMPLETE "$1"; then rm "$3/LOGDIR" "$3/WORDS.TOK"; fi
if grep -q INTERPRETER "$1"; then : > "$3/AGI"; fi
if grep -q DIRECTORY "$1"; then mkdir "$3/VOL.1"; fi
if grep -q VOLUMES "$1"; then : > "$3/VOL.1"; fi
EOF
chmod 0755, "$qvc";

# Stands in for the compiler for web pages, which is only copied
my $wasm = $tmp->child('qvc.wasm');
$wasm->spew_raw("\0asm");

sub commit { git('add', '-A'); git('commit', '-q', '-m', 'test') }

sub import_site (%args)
{
  Questive::Site::Import->new( root => $root, repo => $repo, qvc => "$qvc", qvc_wasm => "$wasm", %args )->import_site;
}

sub dom ($name) { Mojo::DOM58->new($root->child("docs/$name/index.html")->slurp_utf8) }

sub links ($dom, $selector) { [ map { $_->{href} } $dom->find("$selector a[href]")->each ] }

my $index = <<'EOF';
# Test tutorial

| Chapter | Features |
|---|---|
| [1. Zebra](zebra/README.md) | `one` |
| [2. Apple](apple/README.md) | two |

## Before you start

Install it from this repository:

```sh
cargo install --locked --path .
```

Read [the design](../DESIGN.md#goals).
EOF

$repo->mkpath;
$repo->sibling('site')->child('docs')->mkpath;
path('templates')->visit(sub ($file, $) {
  $root->child('templates')->mkpath;
  $file->copy($root->child('templates', $file->basename));
});
$root->child('docs/index.html')->spew_utf8('<div class="nx-footer"><a href="https://example.com">sister</a></div>');

$root->child('docs/js')->mkpath;
path('docs/js', $_)->copy($root->child('docs/js', $_)) for qw( sh_questive.js play.js );
$root->child('docs/images')->mkpath;
path('docs', $_)->copy($root->child('docs', $_)) for 'favicon.ico', map { "images/lighthouse-$_.png" } 16, 32, 48;

git('init', '-q');
put(
  'Cargo.toml'                    => qq{[package]\nversion = "1.0.0"\n},
  'LICENSE'                       => "license\n",
  'THIRD-PARTY-NOTICES.txt'       => "notices\n",
  'web/qvc.js'                    => "// web\n",
  'docs/DESIGN.md'                => "# Design\n",
  'docs/tutorial/README.md'       => $index,
  'docs/tutorial/zebra/README.md' => "# 1. Zebra\n\n[start](../README.md#before-you-start) [source](z.qv) [art](art)\n\n```text\nroom z {\n}\n```\n",
  'docs/tutorial/zebra/z.qv'      => "room z {\n}\n",
  'docs/tutorial/zebra/art/z.agp' => "z",
  'docs/tutorial/apple/README.md' => "# 2. Apple\n\n## What's `new`?\n\n## Same\n\n## Same\n\n[self](#whats-new) [two](#same-1)\n\n`[code](gone.md)`\n",
  'docs/tutorial/apple/a.qv'      => "room a {\n}\n",
  'docs/examples/aaa/README.md'   => "# The last: &lt;one&gt;\n\nAbout & this.\n\n![frame](../bbb/art/00-00.png)\n",
  'docs/examples/aaa/a.qv'        => qq{picture p {\n    file = "../bbb/art/b.agp";\n}\n},
  'docs/examples/bbb/README.md'   => "# early\n\nText.\n",
  'docs/examples/bbb/b.qv'        => qq{picture p {\n    file = "../../tutorial/zebra/art/z.agp";\n}\n},
  'docs/examples/bbb/art/b.agp'   => "b",
  'docs/examples/bbb/art/00-00.png' => "png",
);
commit();
git('tag', 'v1');

import_site( ref => 'v1' );

subtest 'order and navigation' => sub {
  is links(dom('tutorial'), 'ol.qv-games'), [ '/tutorial/zebra/', '/tutorial/apple/' ], 'chapters are in index order';
  is links(dom('examples'), 'ul.qv-games'), [ '/examples/bbb/', '/examples/aaa/' ], 'examples are in title order';
  is links(dom('tutorial/zebra'), 'div.qv-pager'), [ ('/tutorial/apple/') x 2 ], 'first chapter';
  is links(dom('tutorial/apple'), 'div.qv-pager'), [ ('/tutorial/zebra/') x 2 ], 'last chapter';
  is links(dom('examples/aaa'), 'div.qv-pager'), [], 'examples have no order';
};

subtest 'content' => sub {
  my $zebra = dom('tutorial/zebra');
  is $zebra->at('pre.sh_questive')->all_text, "room z {\n}\n", 'source is highlighted';
  is $zebra->find('pre.sh_questive')->size, 1, 'source is not listed twice';
  is dom('tutorial/apple')->at('pre.sh_questive')->all_text, "room a {\n}\n", 'source the README leaves out is listed';
  my %href = map { $_ => 1 } links($zebra, 'article')->@*;
  ok $href{$_}, $_ for '/tutorial/#before-you-start', '/tutorial/zebra/z.qv',
    'https://github.com/questive-tools/questive/tree/v1/docs/tutorial/zebra/art';
  ok +(grep { $_ eq 'https://github.com/questive-tools/questive/blob/v1/docs/DESIGN.md#goals' } links(dom('tutorial'), '')->@*), 'link out of the pages';
  my $aaa = dom('examples/aaa');
  is $aaa->at('title')->text, 'The last: <one>', 'title is escaped';
  is $aaa->at('article img')->{src}, '/examples/bbb/art/00-00.png', 'image';
  ok !$aaa->at('div.nx-banner'), 'no home page banner';
  ok -f $root->child('docs/tutorial/zebra/art/z.agp'), 'resources are copied';
};

subtest 'markdown' => sub {
  my $md = sub ($name) { $root->child("docs/$name/index.md")->slurp_utf8 };
  my $zebra = $md->('tutorial/zebra');
  like $zebra, qr{^# 1\. Zebra\n\n\[start\]\(/tutorial/#before-you-start\) \[source\]\(/tutorial/zebra/z\.qv\) \[art\]\(https://github\.com/questive-tools/questive/tree/v1/docs/tutorial/zebra/art\)\n}, 'links are rewritten';
  like $zebra, qr{^```text\nroom z \{\n\}\n```$}m, 'source is as it was';
  like $zebra, qr{\]\(/tutorial/zebra/questive-zebra\.zip\)}, 'links to download';
  like $md->('tutorial/apple'), qr{^### a\.qv\n\n```questive\nroom a \{\n\}\n```$}m, 'source the README leaves out is listed';
  like $zebra, qr{^\* \[art/z\.agp\]\(/tutorial/zebra/art/z\.agp\)$}m, 'files';
  like $md->('examples/bbb'), qr{^\[!\[art/00-00\.png\]\(/examples/bbb/art/00-00\.png\)\]\(/examples/bbb/art/00-00\.png "art/00-00\.png"\)$}m, 'frames';
  like $md->('tutorial/apple'), qr{^`\[code\]\(gone\.md\)`$}m, 'code is not rewritten';
  like $md->('examples/aaa'), qr{^!\[frame\]\(/examples/bbb/art/00-00\.png\)$}m, 'image';
  my $tutorial = $md->('tutorial');
  like $tutorial, qr{^\| \[1\. Zebra\]\(/tutorial/zebra/\) \| `one` \|$}m, 'chapters';
  like $tutorial, qr{^## Before you start\n\nYou need.*^cargo install --git \S+ --rev [0-9a-f]+ --locked$}ms, 'says how to install the matching compiler';
  unlike $tutorial, qr/--path \.|from this repository/, 'and does not need a checkout';
  like $md->('examples'), qr{^\* \[early\]\(/examples/bbb/\): Text\.\n\* \[The last: \\<one\\>\]\(/examples/aaa/\): About \\& this\.$}m, 'examples';
};

subtest 'pages are made from the markdown' => sub {
  my $import = Questive::Site::Import->new( root => $root, repo => $repo, ref => 'v1', qvc => "$qvc", qvc_wasm => "$wasm" );
  my $mock = mock 'Questive::Site::Import' => ( around => [
    _write_markdown => sub ($orig, $self, $path, @args) {
      $self->$orig($path, @args);
      my $file = $self->{out}->child($path, 'index.md');
      $file->spew_utf8($file->slurp_utf8 =~ s{\A(# .*\n)}{$1\nOnly in $path/index.md\n}r);
    },
  ]);
  my $out = $import->_generate;
  foreach my $path (qw( tutorial tutorial/zebra tutorial/apple examples examples/aaa examples/bbb ))
  {
    like $out->child($path, 'index.html')->slurp_utf8, qr{<p>Only in \Q$path\E/index\.md</p>}, $path;
  }
};

subtest 'download has shared resources, including indirect ones' => sub {
  my $zip = Archive::Zip->new($root->child('docs/examples/aaa/questive-aaa.zip')->stringify);
  my %have = map { $_ => 1 } $zip->memberNames;
  ok $have{"questive-aaa/$_"}, $_ for qw(
    LICENSE docs/examples/aaa/a.qv docs/examples/aaa/README.md
    docs/examples/bbb/art/b.agp docs/tutorial/zebra/art/z.agp
  );
  ok !$have{'questive-aaa/docs/tutorial/apple/a.qv'}, 'nothing unrelated';
};

subtest 'compiled games' => sub {
  my($game) = grep { $_->{url} eq '/examples/bbb/' } decode_json($root->child('docs/import.json')->slurp_raw)->{examples}->@*;
  is $game->{agi}, {
    download => '/examples/bbb/questive-bbb-agi.zip',
    games    => [ { source => 'b.qv', url => '/examples/bbb/agi/b/', files => [qw( LOGDIR OBJECT PICDIR SNDDIR VIEWDIR VOL.0 WORDS.TOK )], save => 'examples__bbb__agi__b' } ],
  }, 'manifest';
  my $source = $root->child('docs/examples/bbb/b.qv')->slurp_raw;
  is $root->child('docs/examples/bbb/agi/b/VOL.0')->slurp_raw, $source, 'published';
  my $zip = Archive::Zip->new($root->child('docs/examples/bbb/questive-bbb-agi.zip')->stringify);
  is [ sort $zip->memberNames ],
     [ map { "questive-bbb-agi/$_" } 'LICENSE', map { "b/$_" } qw( LOGDIR OBJECT PICDIR SNDDIR VIEWDIR VOL.0 WORDS.TOK ) ],
     'the zip has its own directory';
  is $zip->contents('questive-bbb-agi/b/VOL.0'), $source, 'in the zip';
  is $zip->contents('questive-bbb-agi/LICENSE'), $repo->child('LICENSE')->slurp_raw, 'with the licence';
  like dom('examples/bbb')->at('body')->all_text, qr{add questive-bbb-agi/b to ScummVM}, 'the page says which directory';
};

subtest 'compiler for web pages' => sub {
  my $commit = decode_json($root->child('docs/import.json')->slurp_raw)->{commit};
  my %want = ( 'qvc.wasm' => "\0asm", 'qvc.js' => "// web\n", 'LICENSE' => "license\n", 'THIRD-PARTY-NOTICES.txt' => "notices\n" );
  is { map { $_->basename => $_->slurp_raw } $root->child('docs/qvc', $commit)->children }, \%want, 'published with its licences';
  is [ map { $_->basename } $root->child('docs/qvc')->children ], [ $commit ], 'for this commit only';
  my $play = dom('examples/bbb')->at('.qv-play');
  is $play->{'data-commit'}, $commit, 'the page has the commit';
  is $play->{'data-project'}, '/examples/bbb/questive-bbb.zip', 'the page has the project';
  my $edit = $play->at('button[data-main]');
  is [ $edit->{'data-main'}, $edit->{'data-save'} ], [ 'b.qv', 'examples__bbb__agi__b' ], 'and a button to edit it';
};

subtest 'names of saves' => sub {
  my $name = sub ($url) { Questive::Site::Import->save_name($url) };
  is $name->('/examples/the-squall/agi/squall/'), 'examples__the-squall__agi__squall', 'readable';
  my @urls = map { "/examples/$_/" } qw( a-b/agi/c a/agi/b-c a_/agi/b a/agi/_b a__agi/b a/agi/b a_2fagi/b a.b/agi/c a_2eb/agi/c A/agi/b ), "\x{e9}/agi/b", "\x{c3}\x{a9}/agi/b";
  my %names = map { $name->($_) => 1 } @urls;
  is scalar(keys %names), scalar(@urls), 'different for every game';
  is [ grep { !/^[A-Za-z0-9_-]{1,100}$/ } map { ($_, "${_}__edited") } keys %names ], [], 'allowed by the player';
  like dies { $name->('/examples/' . 'a' x 100 . '/agi/b/') }, qr/too long to name saves after/, 'too long';
};

subtest 'compiler' => sub {
  my $commit = decode_json($root->child('docs/import.json')->slurp_raw)->{commit};
  foreach my $page (qw( tutorial tutorial/zebra examples/aaa ))
  {
    my $text = dom($page)->at('body')->all_text;
    like $text, qr{cargo install --git https://github\.com/questive-tools/questive --rev $commit --locked}, "$page has the matching version";
    unlike $text, qr/--path \.|from this repository/, "$page does not need a checkout";
  }
};

subtest 'release downloads' => sub {
  my $pages = sub { map { dom($_) } qw( tutorial tutorial/zebra examples/aaa ) };
  is [ map { $_->find('a[href*="/releases/download/"]')->size } $pages->() ], [ 0, 0, 0 ], 'none for a tag which is not a version';
  git('tag', 'v1.2.3');
  import_site( ref => 'v1.2.3' );
  my $base = 'https://github.com/questive-tools/questive/releases/download/v1.2.3';
  foreach my $page ($pages->())
  {
    my %href = map { $_ => 1 } links($page, '')->@*;
    ok $href{"$base/$_"}, $_ for 'qvc-v1.2.3-x86_64-pc-windows-msvc-installer.exe', 'questive_1.2.3-1_amd64.deb';
    like $page->at('body')->all_text, qr/cargo install --git/, 'cargo is still there';
  }
  import_site( ref => 'v1' );
};

subtest 'manifest' => sub {
  my $manifest = decode_json($root->child('docs/import.json')->slurp_raw);
  is $manifest->{tag}, 'v1', 'tag';
  is $manifest->{tutorial}->[0]->{main}, ['z.qv'], 'entry point';
  like $manifest->{commit}, qr/^[0-9a-f]{40,}$/, 'commit';
};

is [ Questive::Site::Import->new( root => $root, repo => $repo, ref => 'v1', qvc => "$qvc", qvc_wasm => "$wasm" )->compare ], [], 'importing again gives the same files';

sub refused ($name, $error, %files)
{
  subtest $name => sub {
    my %before = map { $_ => $root->child($_)->slurp_raw } qw( docs/import.json docs/tutorial/index.html );
    git('checkout', '-q', '-f', 'v1');
    put(%files);
    commit();
    like dies { import_site() }, $error, 'fails';
    is { map { $_ => $root->child($_)->slurp_raw } keys %before }, \%before, 'published pages are untouched';
    is [ grep { /\.import-/ } $root->children ], [], 'nothing is left behind';
  };
}

subtest 'other markdown in a game' => sub {
  git('checkout', '-q', '-f', 'v1');
  put(
    'docs/examples/bbb/README.md' => "# early\n\n[help](HELP.md#two)\n",
    'docs/examples/bbb/HELP.md'   => "# Help & hints\n\n[back](README.md)\n\n## Two\n\n| a |\n|---|\n| b |\n",
    'docs/examples/bbb/more/x.md' => "# More\n\n[help](../HELP.md)\n",
  );
  commit();
  import_site();
  my $dir = $root->child('docs/examples/bbb');
  my $has = sub ($dom, $url) { scalar grep { $_ eq $url } links($dom, '')->@* };
  my $html = sub ($name) { Mojo::DOM58->new($dir->child($name)->slurp_utf8) };
  ok $has->(dom('examples/bbb'), '/examples/bbb/HELP.html#two'), 'the game links to the page';
  my $help = $html->('HELP.html');
  is $help->at('title')->text, 'Help & hints', 'title';
  ok $has->($help, '/examples/bbb/'), 'which links back';
  ok $help->at('div.qv-table'), 'and is rendered as others are';
  my $commit = decode_json($root->child('docs/import.json')->slurp_raw)->{commit};
  is $help->at('p.qv-source a')->{href}, "https://github.com/questive-tools/questive/blob/$commit/docs/examples/bbb/HELP.md", 'and says where it is from';
  like $dir->child('HELP.md')->slurp_utf8, qr{^\[back\]\(/examples/bbb/\)$}m, 'links in the Markdown are rewritten';
  ok $has->($html->('more/x.html'), '/examples/bbb/HELP.html'), 'in a directory';
  my($game) = grep { $_->{url} eq '/examples/bbb/' } decode_json($root->child('docs/import.json')->slurp_raw)->{examples}->@*;
  is [ grep { /\.md$/ } $game->{files}->@* ], [], 'it is a page, and not one of the files';
  ok +Archive::Zip->new($dir->child('questive-bbb.zip')->stringify)->memberNamed('questive-bbb/docs/examples/bbb/HELP.md'), 'and is in the download';
  import_site( ref => 'v1' );
};

refused 'other markdown without a title', qr{examples/bbb/HELP\.md has no title}, 'docs/examples/bbb/HELP.md' => "Help.\n";
refused 'broken link in other markdown', qr{docs/examples/bbb/HELP\.md: broken link gone\.md}, 'docs/examples/bbb/HELP.md' => "# Help\n\n[x](gone.md)\n";
refused 'broken link', qr/broken link nowhere\.md/, 'docs/examples/bbb/README.md' => "# early\n\n[x](nowhere.md)\n";
refused 'broken anchor', qr/no such anchor .*#nowhere/, 'docs/examples/bbb/README.md' => "# early\n\n[x](../aaa/README.md#nowhere)\n";
refused 'link which is not inline', qr{docs/examples/bbb/README\.md: only inline links}, 'docs/examples/bbb/README.md' => "# early\n\n[x][y]\n\n[y]: ../aaa/README.md\n";
refused 'missing resource', qr/missing resource gone\.agp/, 'docs/examples/bbb/b.qv' => qq{picture p {\n    file = "gone.agp";\n}\n};
refused 'chapter not in the index', qr{missing from docs/tutorial/README\.md: /tutorial/new/},
  'docs/tutorial/new/README.md' => "# New\n", 'docs/tutorial/new/n.qv' => "room n {\n}\n";

refused 'game which does not compile', qr{examples/bbb: b\.qv does not compile}, 'docs/examples/bbb/b.qv' => "BROKEN\n";
refused 'game without all of its files', qr{examples/bbb: b\.qv compiled without LOGDIR WORDS\.TOK$}m, 'docs/examples/bbb/b.qv' => "INCOMPLETE\n";
refused 'game with another file', qr{examples/bbb: b\.qv compiled to unexpected AGI$}m, 'docs/examples/bbb/b.qv' => "INTERPRETER\n";
refused 'game with a directory', qr{examples/bbb: b\.qv compiled to unexpected VOL\.1$}m, 'docs/examples/bbb/b.qv' => "DIRECTORY\n";
refused 'no licence', qr{no LICENSE to include}, 'LICENSE' => undef;
refused 'no compiler for web pages', qr{has no compiler for web pages}, 'web/qvc.js' => undef;
refused 'compiler of another version', qr{is qvc 1\.0\.0, but these games are for qvc 2\.0\.0},
  'Cargo.toml' => qq{[package]\nversion = "2.0.0"\n};
refused 'only nested sources', qr{docs/examples/bbb has no \.qv file at its top level},
  'docs/examples/bbb/b.qv' => undef, 'docs/examples/bbb/src/b.qv' => "room b {\n}\n";

{
  # The home page is not generated, so it still has the link afterwards.
  my $home = $root->child('docs/index.html');
  my $html = $home->slurp_utf8;
  $home->append_utf8('<a href="/tutorial/apple/">apple</a>');
  refused 'page renamed which the home page links to', qr{^index\.html: broken link /tutorial/apple/$}m,
    'docs/tutorial/README.md'       => $index =~ s{apple/README}{pear/README}r,
    'docs/tutorial/pear/README.md'  => "# 2. Apple\n",
    'docs/tutorial/pear/a.qv'       => "room a {\n}\n",
    'docs/tutorial/apple/README.md' => undef,
    'docs/tutorial/apple/a.qv'      => undef;
  $home->spew_utf8($html);
}

# This page is in the published site, but would not be in the new one.
refused 'link to a page which is being removed', qr{^examples/bbb/index\.html: broken link /examples/aaa/$}m,
  'docs/examples/aaa/README.md' => undef,
  'docs/examples/aaa/a.qv'      => undef,
  'docs/examples/bbb/README.md' => qq{# early\n\n<area href="/examples/aaa/">\n};

subtest 'chapter and example with the same directory name' => sub {
  git('checkout', '-q', '-f', 'v1');
  put(
    'docs/examples/zebra/README.md'    => "# Zebra example\n\nIt is not like aaa.\n",
    'docs/examples/zebra/z.qv'         => qq{// not "aaa"\npicture p {\n    file = "../../tutorial/zebra/art/z.agp";\n}\n},
    'docs/examples/zebra/art/make.py'  => "# aaa\nprint('aaa is not used')\n",
    'docs/examples/script/README.md'   => "# Script\n\nText.\n",
    'docs/examples/script/s.qv'        => "room s {\n}\n",
    'docs/examples/script/art/make.py' => qq{X = HERE.parents[1] / "zebra" / "art" / "make.py"\n},
  );
  commit();
  import_site();
  my %shared = map { $_->{url} => $_->{shared} }
               map { @$_ } decode_json($root->child('docs/import.json')->slurp_raw)->@{qw( tutorial examples )};
  is $shared{'/examples/zebra/'}, ['/tutorial/zebra/'], 'the example uses the chapter';
  is $shared{'/tutorial/zebra/'}, [], 'the chapter does not use the example';
  is $shared{'/examples/script/'}, ['/tutorial/zebra/', '/examples/zebra/'], 'a script uses the example, and so the chapter';
  my $zip = Archive::Zip->new($root->child('docs/examples/zebra/questive-zebra.zip')->stringify);
  ok $zip->memberNamed("questive-zebra/$_"), $_ for 'docs/tutorial/zebra/art/z.agp', 'docs/examples/zebra/z.qv';
};

subtest 'game with more volumes' => sub {
  git('checkout', '-q', '-f', 'v1');
  put('docs/examples/bbb/b.qv' => "// VOLUMES\nroom b {\n}\n");
  commit();
  import_site();
  ok -f $root->child('docs/examples/bbb/agi/b/VOL.1'), 'published';
};

subtest 'new content is found, and old content removed' => sub {
  git('checkout', '-q', '-f', 'v1');
  git('rm', '-q', '-r', 'docs/examples/aaa');
  put('docs/examples/ccc/README.md' => "# A new one\n\nNew.\n", 'docs/examples/ccc/c.qv' => "room c {\n}\n");
  commit();
  import_site();
  is links(dom('examples'), 'ul.qv-games'), [ '/examples/ccc/', '/examples/bbb/' ], 'list';
  ok !-e $root->child('docs/examples/aaa'), 'removed';
};

subtest 'pages this did not generate are not replaced' => sub {
  $root->child('docs/import.json')->remove;
  like dies { import_site() }, qr/was not generated by this script/, 'fails';
};

done_testing;
