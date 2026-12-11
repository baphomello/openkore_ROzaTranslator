#!/usr/bin/env perl
use strict;
use warnings;
use Getopt::Long qw(GetOptions);
use JSON::PP ();
use File::Basename qw(dirname);
use File::Temp qw(tempfile);

my ($input, $output, $language);
GetOptions('input=s' => \$input, 'output=s' => \$output, 'lang=s' => \$language)
	or die "Usage: perl tools/roza-item-dictionary.pl --lang en|pt|es --input CATALOG --output FILE\n";
die "Usage: perl tools/roza-item-dictionary.pl --lang en|pt|es --input CATALOG --output FILE\n"
	unless defined($input) && defined($output) && defined($language) && $language =~ /\A(?:en|pt|es)\z/;
open my $source, '<:raw', $input or die "Cannot read catalog: $!\n";
local $/;
my $catalog = eval { JSON::PP->new->utf8->decode(<$source>) };
die "Invalid item catalog\n" if $@ || ref($catalog) ne 'HASH' || !$catalog->{complete} || ref($catalog->{entries}) ne 'ARRAY';
close $source or die "Cannot close catalog: $!\n";
my %names;
for my $entry (@{$catalog->{entries}}) {
	next unless ref($entry) eq 'HASH' && defined($entry->{id}) && $entry->{id} =~ /\A[1-9][0-9]*\z/ && ref($entry->{values}) eq 'ARRAY';
	for my $field (@{$entry->{values}}) {
		next unless ref($field) eq 'HASH' && ($field->{field} || '') eq 'Name' && ($field->{locale} || '') eq $language;
		my $value = $field->{value};
		next unless defined($value) && !ref($value) && length($value);
		die "Conflicting names for item $entry->{id}\n" if exists($names{$entry->{id}}) && $names{$entry->{id}} ne $value;
		$names{$entry->{id}} = $value;
	}
}
die "No item names found for $language\n" unless keys %names;
my ($temp, $temp_path) = tempfile('.roza-items-XXXXXXXX', DIR => dirname($output), UNLINK => 1);
binmode($temp, ':raw') or die "Cannot set temporary output mode: $!\n";
print {$temp} JSON::PP->new->canonical->ascii->encode(\%names) or die "Cannot write dictionary: $!\n";
close $temp or die "Cannot close dictionary: $!\n";
link($temp_path, $output) or die "Cannot create output without overwriting: $!\n";
print scalar(keys %names), " item names written ($language)\n";
