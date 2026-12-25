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

  foreach my $game (@games)
  {
    subtest $game->{url} => sub {
      my $page = Mojo::DOM58->new($docs->child($game->{url}, 'index.html')->slurp_utf8);
      my %listing = map { $_->all_text => 1 } $page->find('pre.sh_questive')->each;
      my %link    = map { $_->{href}   => 1 } $page->find('a[href]')->each;
      ok $link{$game->{download}}, 'links to download';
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

done_testing;
