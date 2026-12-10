use strict;
use warnings;
use utf8;
use FindBin qw($RealBin);
use Test::More;
use File::Temp qw(tempdir);
use MIME::Base64 qw(encode_base64);
use Encode qw(encode);
use JSON::PP ();

my $dir = tempdir(CLEANUP => 1);
my $csv = "$dir/input.csv";
open my $input, '>:raw', $csv or die $!;
my @columns = ('') x 16;
$columns[0] = 'example';
$columns[2] = encode_base64(encode('UTF-8', 'Save'), '');
$columns[7] = encode_base64(encode('UTF-8', 'Salvar'), '');
$columns[15] = encode_base64(encode('UTF-8', 'Guardar'), '');
print {$input} join(',', @columns), "\n";
close $input;

my $tool = "$RealBin/../tools/roza-dictionary.pl";
for my $case ([en => 'Save'], [pt => 'Salvar'], [es => 'Guardar']) {
	my $output = "$dir/$case->[0].json";
	is(system($^X, $tool, '--lang', $case->[0], '--output', $output, $csv), 0, "$case->[0] dictionary generated");
	open my $fh, '<:raw', $output or die $!;
	local $/;
	my $dictionary = JSON::PP->new->utf8->decode(<$fh>);
	is($dictionary->{example}, $case->[1], "$case->[0] uses the correct column");
}
done_testing();
