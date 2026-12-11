#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
use FindBin qw($RealBin);
use File::Temp qw(tempdir);
use JSON::PP ();
use Test::More;

my $dir = tempdir(CLEANUP => 1);
my $input = "$dir/catalog.json";
my $output = "$dir/items.json";
my $generator = "$RealBin/../tools/roza-item-dictionary.pl";
my $catalog = {complete => JSON::PP::true, entries => [
	{id => 2301, values => [{field => 'Name', locale => 'pt', value => 'Camisa de Algodão'}, {field => 'Description', locale => 'pt', value => 'ignored'}]},
	{id => 1201, values => [{field => 'Name', locale => 'pt', value => 'Faca'}]},
	{id => 501, values => [{field => 'Name', locale => 'en', value => 'Red Potion'}]},
]};
open my $fh, '>:raw', $input or die $!;
print {$fh} JSON::PP->new->utf8->encode($catalog);
close $fh;
is(system($^X, $generator, '--lang', 'pt', '--input', $input, '--output', $output), 0, 'generates names from a complete catalog');
open my $dict, '<:raw', $output or die $!;
local $/;
my $map = JSON::PP->new->utf8->decode(<$dict>);
close $dict;
is_deeply($map, {2301 => 'Camisa de Algodão', 1201 => 'Faca'}, 'selects only the requested locale and Name fields');
ok(system($^X, $generator, '--lang', 'pt', '--input', $input, '--output', $output) != 0, 'refuses to overwrite a generated dictionary');
done_testing();
