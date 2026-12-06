#!/usr/bin/env perl

use strict;
use warnings;
use XOR 0.11;

my $xor = XOR->new(
  root => '.',
  org  => 'questive-tools',
  site_name => 'questive.wdlabs.com',
);

$xor->builder->build;
