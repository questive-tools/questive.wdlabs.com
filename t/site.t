use Test2::V0;
use 5.036;
use lib 'lib';
use Archive::Zip;
use JSON::MaybeXS qw( decode_json );
use Path::Tiny qw( path );
use Mojo::DOM58;
use Questive::Site::Import;

# Checks the pages as published in docs.

my $docs = path('docs');
my $manifest = decode_json($docs->child('import.json')->slurp_raw);
my %saves;

is [ Questive::Site::Import->check_links(Questive::Site::Import->site_files($docs)) ], [], 'links, images and anchors';

foreach my $section (qw( tutorial examples ))
{
  my @games = $manifest->{$section}->@*;
  ok scalar(@games), "$section has games";
  my $index = Mojo::DOM58->new($docs->child($section, 'index.html')->slurp_utf8);
  is [ map { $_->{href} } $index->find('.qv-games > li > a')->each ], [ map { $_->{url} } @games ], "$section list is complete";

  my $markdown = $docs->child($section, 'index.md')->slurp_utf8;
  is [ grep { index($markdown, "]($_->{url})") < 0 } @games ], [], "$section Markdown list is complete";

  foreach my $game (@games)
  {
    subtest $game->{url} => sub {
      my $page = Mojo::DOM58->new($docs->child($game->{url}, 'index.html')->slurp_utf8);
      my %listing = map { $_->all_text => 1 } $page->find('pre.sh_questive')->each;
      my %link    = map { $_->{href}   => 1 } $page->find('a[href]')->each;
      ok $link{$game->{download}}, 'links to download';
      like $docs->child($game->{url}, 'index.md')->slurp_utf8, qr/^# \Q$game->{title}\E\n.*\]\(\Q$game->{download}\E\)/s, 'has Markdown, which does too';
      ok scalar($game->{main}->@*), 'has a source to compile';
      like $page->at('#install-qvc ~ pre')->all_text, qr/--rev $manifest->{commit}\b/, 'says how to install the matching compiler';
      my $agi_zip = Archive::Zip->new($docs->child($game->{agi}->{download})->stringify);
      ok $link{$game->{agi}->{download}}, 'links to compiled game';
      my($agi_top) = $game->{agi}->{download} =~ m{([^/]+)\.zip$};
      is [ grep { !m{^\Q$agi_top\E/} } $agi_zip->memberNames ], [], 'it unpacks to its own directory';
      like $agi_zip->contents("$agi_top/LICENSE"), qr/^MIT License\n\nCopyright/, 'it has the licence';
      is [ map { $_->{source} } $game->{agi}->{games}->@* ], $game->{main}, 'every source is compiled';
      foreach my $agi ($game->{agi}->{games}->@*)
      {
        my($name) = $agi->{url} =~ m{([^/]+)/$};
        is $agi->{files}, bag { item $_ for qw( LOGDIR OBJECT PICDIR SNDDIR VIEWDIR VOL.0 WORDS.TOK ); end }, 'has the AGI files, and no interpreter';
        ok $agi_zip->contents("$agi_top/$name/$_") eq $docs->child($agi->{url}, $_)->slurp_raw, "$_ is in the zip" for $agi->{files}->@*;
      }
      is
        [ map { [ $_->{'data-agi'}, $_->{'data-save'}, split / /, $_->{'data-files'} ] } $page->find('.qv-play button[data-agi]')->each ],
        [ map { [ $_->{url}, $_->{save}, $_->{files}->@* ] } $game->{agi}->{games}->@* ],
        'every compiled game has a button to play it';
      is
        [ map { [ $_->{'data-main'}, $_->{'data-save'} ] } $page->find('.qv-play button[data-main]')->each ],
        [ map { [ $_->{source}, $_->{save} ] } $game->{agi}->{games}->@* ],
        'and one to edit it';
      is $page->at('.qv-play')->{'data-project'}, $game->{download}, 'which has the project';
      is "/qvc/@{[ $page->at('.qv-play')->{'data-commit'} ]}/", $manifest->{qvc}->{url}, 'and the compiler from the same commit';
      ok $page->at('script[src="/js/play.js"]'), 'has the script for it';
      is $page->at('.qv-play')->{'data-download'}, $game->{agi}->{download}, 'and the download to offer if it does not play';
      ok !$saves{$_->{save}}++, "$_->{save} is only used once" for $game->{agi}->{games}->@*;
      my $zip = Archive::Zip->new($docs->child($game->{download})->stringify);
      my($prefix) = $game->{download} =~ m{([^/]+)\.zip$};
      foreach my $file ($game->{files}->@*)
      {
        my $content = $docs->child($game->{url}, $file)->slurp_raw;
        ok $link{"$game->{url}$file"}, "$file is linked";
        ok $zip->contents("$prefix/docs$game->{url}$file") eq $content, "$file is in the download";
        ok $listing{$docs->child($game->{url}, $file)->slurp_utf8}, "$file is listed" if $file =~ /\.qv$/;
      }
    };
  }
}

subtest 'markdown' => sub {
  my $files = Questive::Site::Import->site_files($docs);
  is [ grep { /\.html$/ && !$files->{s/\.html$/.md/r} } sort keys %$files ], [], 'every page has the Markdown it is made from';
  is [ grep { /\.md$/ && !$files->{s/\.md$/.html/r} } sort keys %$files ], [], 'and all Markdown has a page';
};

subtest 'icons' => sub {
  my $png_size = sub ($data) { join 'x', unpack 'x16 N N', $data };
  my @pages = ('index.html', 'tutorial/index.html', 'examples/index.html',
    map { substr("$_->{url}index.html", 1) } map { $manifest->{$_}->@* } qw( tutorial examples ));
  is scalar(@pages), 3 + $manifest->{tutorial}->@* + $manifest->{examples}->@*, 'every page';
  foreach my $path (@pages) {
    my $page = Mojo::DOM58->new($docs->child($path)->slurp_utf8);
    my $icons = $page->find('head > link[rel=icon]');
    is $icons->map(attr => 'href')->to_array, [ '/favicon.ico', map { "/images/lighthouse-$_.png" } 16, 32, 48 ], "$path has the icons";
    my $home = $page->at('.nx-header-title > a[href="/"] > img');
    is $home->{alt}, 'Questive home', 'and a link home, which has a name';
  }
  foreach my $size (16, 32, 48) {
    is $png_size->($docs->child("images/lighthouse-$size.png")->slurp_raw), "${size}x$size", "the $size pixel one is that size";
  }
  my $ico = $docs->child('favicon.ico')->slurp_raw;
  my(undef, $type, $count) = unpack 'v3', $ico;
  is [ $type, $count ], [ 1, 3 ], 'favicon.ico has three';
  is [ map { my($size, $at) = unpack 'V2', substr $ico, 6 + 16 * $_ + 8, 8; $png_size->(substr $ico, $at, $size) } 0 .. 2 ],
    [ '16x16', '32x32', '48x48' ], 'of each size';
};

done_testing;
