#!/usr/bin/env perl

use strict;
use warnings;
use XOR 0.11;

my $xor = XOR->new(
  root => '.',
  org  => 'questive-tools',
  site_name => 'questive.wdlabs.com',
);

# XOR makes a page from every .md file, but import.pl has already made the ones
# for the tutorial and examples.
my $visit = \&Path::Tiny::visit;
no warnings 'redefine';
local *Path::Tiny::visit = sub {
  my($dir, $callback, @options) = @_;
  $visit->($dir, sub {
    return if $_[0]->relative($xor->docs_root) =~ m{^(?:tutorial|examples)/};
    $callback->(@_);
  }, @options);
};

$xor->builder->build;
