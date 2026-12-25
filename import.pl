#!/usr/bin/env perl

use strict;
use warnings;
use 5.036;
use FindBin ();
use lib "$FindBin::Bin/lib";
use Getopt::Long qw( GetOptions );
use JSON::MaybeXS qw( decode_json );
use Path::Tiny qw( path );
use Pod::Usage qw( pod2usage );
use Questive::Site::Import;

GetOptions(
  'repo=s' => \my $repo,
  'ref=s'  => \my $ref,
  'qvc=s'  => \my $qvc,
  'check'  => \my $check,
  'help'   => \my $help,
) or pod2usage(2);
pod2usage(-verbose => 2) if $help;
pod2usage(2) if @ARGV;

my $root = path($FindBin::Bin);

if($check && !defined $ref)
{
  my $manifest = decode_json($root->child('docs/import.json')->slurp_raw);
  $ref = $manifest->{tag} // $manifest->{commit};
}

my $clone;
if(!defined $repo)
{
  $clone = Path::Tiny->tempdir;
  $repo = $clone->child('questive');
  system('git', 'clone', '--quiet', '--bare', Questive::Site::Import::GITHUB, "$repo") == 0
    or die "unable to clone @{[ Questive::Site::Import::GITHUB ]}\n";
}

my $import = Questive::Site::Import->new( root => $root, repo => $repo, ref => $ref, qvc => $qvc );
my $version = join ' ', grep { defined } $import->tag, $import->commit;

if($check)
{
  my @different = $import->compare;
  die join("\n", "docs does not match an import of $version:", @different), "\n" if @different;
  say "docs matches an import of $version";
}
else
{
  $import->import_site;
  say "imported $version";
}

__END__

=head1 NAME

import.pl - Generate /tutorial/ and /examples/ from questive-tools/questive

=head1 SYNOPSIS

 ./import.pl [--repo DIR] [--ref REF] [--qvc PATH] [--check]

=head1 OPTIONS

=head2 --repo DIR

A git checkout of questive-tools/questive. Only committed content is used.
The default is a temporary clone from GitHub.

=head2 --ref REF

The tag, branch or commit to import. The default is C<HEAD>, or with
C<--check> the version recorded in C<docs/import.json>.

=head2 --qvc PATH

The compiler to build the games with, instead of building it from the imported
source. Rust is needed either way, as the compiler for web pages is always
built, with C<rustup target add wasm32-unknown-unknown>.

This one is trusted to be built from the imported commit. Its version must be
the same, but many commits have the same version, so that does not prove it. If
it was built from another commit, the games may not match the commit which
C<docs/import.json> records. Without this option, C<--check> shows whether they
do.

=head2 --check

Change nothing, and fail if C<docs> is not what importing would generate. It
needs the version of Rust which C<docs/import.json> records.

=cut
