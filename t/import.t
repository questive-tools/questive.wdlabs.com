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
    $file->parent->mkpath;
    $file->spew_utf8($files{$name});
  }
}

sub commit { git('add', '-A'); git('commit', '-q', '-m', 'test') }

sub import_site (%args)
{
  Questive::Site::Import->new( root => $root, repo => $repo, %args )->import_site;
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
path('docs/js/sh_questive.js')->copy($root->child('docs/js/sh_questive.js'));

git('init', '-q');
put(
  'LICENSE'                       => "license\n",
  'docs/DESIGN.md'                => "# Design\n",
  'docs/tutorial/README.md'       => $index,
  'docs/tutorial/zebra/README.md' => "# 1. Zebra\n\n[start](../README.md#before-you-start) [source](z.qv) [art](art)\n\n```text\nroom z {\n}\n```\n",
  'docs/tutorial/zebra/z.qv'      => "room z {\n}\n",
  'docs/tutorial/zebra/art/z.agp' => "z",
  'docs/tutorial/apple/README.md' => "# 2. Apple\n\n## What's `new`?\n\n## Same\n\n## Same\n\n[self](#whats-new) [two](#same-1)\n",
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
  is $zebra->find('pre')->size, 1, 'source is not listed twice';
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

subtest 'download has shared resources, including indirect ones' => sub {
  my $zip = Archive::Zip->new($root->child('docs/examples/aaa/questive-aaa.zip')->stringify);
  my %have = map { $_ => 1 } $zip->memberNames;
  ok $have{"questive-aaa/$_"}, $_ for qw(
    LICENSE docs/examples/aaa/a.qv docs/examples/aaa/README.md
    docs/examples/bbb/art/b.agp docs/tutorial/zebra/art/z.agp
  );
  ok !$have{'questive-aaa/docs/tutorial/apple/a.qv'}, 'nothing unrelated';
};

subtest 'manifest' => sub {
  my $manifest = decode_json($root->child('docs/import.json')->slurp_raw);
  is $manifest->{tag}, 'v1', 'tag';
  like $manifest->{commit}, qr/^[0-9a-f]{40,}$/, 'commit';
};

is [ Questive::Site::Import->new( root => $root, repo => $repo, ref => 'v1' )->compare ], [], 'importing again gives the same files';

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

refused 'broken link', qr/broken link nowhere\.md/, 'docs/examples/bbb/README.md' => "# early\n\n[x](nowhere.md)\n";
refused 'broken anchor', qr/no such anchor .*#nowhere/, 'docs/examples/bbb/README.md' => "# early\n\n[x](../aaa/README.md#nowhere)\n";
refused 'missing resource', qr/missing resource gone\.agp/, 'docs/examples/bbb/b.qv' => qq{picture p {\n    file = "gone.agp";\n}\n};
refused 'chapter not in the index', qr{missing from docs/tutorial/README\.md: /tutorial/new/},
  'docs/tutorial/new/README.md' => "# New\n", 'docs/tutorial/new/n.qv' => "room n {\n}\n";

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
