#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
use FindBin qw($RealBin);
BEGIN { die "Set OPENKORE_ROOT to the OpenKore installation\n" unless $ENV{OPENKORE_ROOT}; }
use lib "$ENV{OPENKORE_ROOT}/src", "$ENV{OPENKORE_ROOT}/src/deps";
# Some OpenKore runtimes have no JSON::PP. The plugin must load without it, so
# any attempt to load it fails here instead of passing on a developer machine.
BEGIN { unshift @INC, sub { die "JSON::PP is not available in this runtime\n" if $_[1] eq 'JSON/PP.pm'; return } }
use Test::More;
use File::Temp qw(tempdir);
use File::Copy qw(copy);
use File::Path qw(make_path);
use JSON::Tiny ();
use I18N qw(bytesToString);
use Globals;
use Plugins;
use Actor;
use Actor::You;
use Actor::Item;
use Misc ();

my $dir = tempdir(CLEANUP => 1);
copy("$RealBin/../ROzaTranslator.pl", "$dir/ROzaTranslator.pl") or die $!;
make_path("$dir/dictionaries");
sub write_settings {
	my ($language, $directory) = @_;
	open my $fh, '>:raw', "$dir/ROzaTranslator.ini" or die $!;
	print {$fh} "[translator]\nlanguage = $language\n";
	print {$fh} "dictionary_directory = $directory\n" if defined $directory;
	close $fh;
}
for my $pair ([en => 'Save Service'], [pt => 'Serviço de Salvar'], [es => 'Servicio de Guardar']) {
	open my $fh, '>:raw', "$dir/dictionaries/$pair->[0].json" or die $!;
	print {$fh} JSON::Tiny::encode_json({option => $pair->[1], actor => 'Kafra Employee', fmt => 'Hello {0}', part => 'Poring'});
	close $fh;
}
for my $pair ([en => 'Cotton Shirt'], [pt => 'Camisa de Algodão'], [es => 'Camisa de Algodón']) {
	open my $fh, '>:raw', "$dir/dictionaries/items-$pair->[0].json" or die $!;
	print {$fh} JSON::Tiny::encode_json({2301 => $pair->[1]});
	close $fh;
}
$Globals::items_lut{2301} = 'original armor';
$Globals::items_lut{9999} = 'unrelated item';
sub actor_name {
	my ($name) = @_;
	my $actor = Actor->new('NPC');
	$actor->{ID} = pack('V', 7);
	$actor->setName($name);
	return $actor->name;
}
my $actor = "\x1cactor\x1c";
my $option = "\x1coption\x1c";
my @startup_warnings;
{
	local $SIG{__WARN__} = sub { push @startup_warnings, @_ };
	delete $Globals::config{master};
	Plugins::load("$dir/ROzaTranslator.pl");
	$Globals::config{master} = 'Startup Zero';
	$Globals::masterServers{'Startup Zero'} = {serverType => 'ROza'};
	$Globals::masterServer = {serverEncoding => 'Western'};
	Plugins::callHook('start3');
	is(bytesToString($option), 'Save Service', 'startup hook loads translations after server configuration becomes available');
	Plugins::unload('ROzaTranslator');
}
ok(!grep(/uninitialized.*master/i, @startup_warnings), 'loading before server configuration does not warn');
my $existing = Actor->new('NPC');
$existing->{ID} = pack('V', 8);
$existing->setName($actor);
$Globals::npcsList = [$existing];
$Globals::config{master} = 'Synthetic Zero';
$Globals::masterServers{'Synthetic Zero'} = {serverType => 'ROza'};
$Globals::masterServer = {serverEncoding => 'Western'};
$Globals::char = Actor::You->new();
my $inventory_item = Actor::Item->new('original armor');
$inventory_item->{ID} = pack('v', 2);
$inventory_item->{nameID} = 2301;
$inventory_item->{cards} = "\0" x 8;
$inventory_item->{name} = 'original armor';
$Globals::char->inventory->add($inventory_item);
$Globals::config{rozaTranslatorLanguage} = 'pt';
Plugins::load("$dir/ROzaTranslator.pl");
is($Globals::items_lut{2301}, 'Cotton Shirt', 'loading overlays the English item name');
is($inventory_item->{name}, 'Cotton Shirt', 'existing inventory item name is refreshed');
ok($Globals::char->inventory->getByName('Cotton Shirt'), 'inventory lookup tracks the refreshed item name');
is($Globals::items_lut{9999}, 'unrelated item', 'items absent from the dictionary remain unchanged');
is($existing->name, 'Kafra Employee', 'loading translates NPCs already present in memory');
is(actor_name($actor), 'Kafra Employee', 'actor names use the English default');
is(bytesToString($option), 'Save Service', 'NPC text can use the English default');
delete $Globals::config{rozaTranslatorLanguage};
is(bytesToString("Before $option after"), 'Before Save Service after', 'tokens embedded in text are translated');
is(bytesToString("\x1cmissing\x1c"), "\x1cmissing\x1c", 'unknown tokens are preserved');
is(bytesToString('A literal name'), 'A literal name', 'ordinary text is preserved');
is(bytesToString("\x1cfmt\x1dPoring\x1c"), 'Hello Poring', 'composite token inserts its argument');
is(bytesToString("\x1cfmt\x1d\x1cpart\x1c\x1c"), 'Hello Poring', 'nested argument token is translated');
is(bytesToString("\x1cmissing\x1dvalue\x1c"), "\x1cmissing\x1dvalue\x1c", 'unrecognized composite token is preserved');
my $menu = bytesToString("\x1coption\x1c:\x1cactor\x1c");
my @responses = split /:/, $menu;
Plugins::callHook('pre/npc_talk_responses', {responses => \@responses});
is_deeply(\@responses, ['Save Service', 'Kafra Employee'], 'individual NPC menu options are translated');
my %all;
Plugins::callHook('ROzaTranslator/translate', {text => $option, languages => [qw(en pt es)], translations => \%all});
is_deeply(\%all, {en => 'Save Service', pt => 'Serviço de Salvar', es => 'Servicio de Guardar'}, 'a text can be read in every language, not only the active one');
my %nested;
Plugins::callHook('ROzaTranslator/translate', {text => "\x1cfmt\x1d$option\x1c", languages => [qw(en pt es)], translations => \%nested});
is_deeply(\%nested, {en => 'Hello Save Service', pt => 'Hello Serviço de Salvar', es => 'Hello Servicio de Guardar'}, 'a nested token is read with the dictionary of the language asked for');
my %mixed;
Plugins::callHook('ROzaTranslator/translate', {text => "\x1cmissing\x1c", languages => [qw(en xx pt)], translations => \%mixed});
is_deeply(\%mixed, {en => "\x1cmissing\x1c", pt => "\x1cmissing\x1c"}, 'an unknown key stays a token and an unknown language is ignored');
my %plain;
Plugins::callHook('ROzaTranslator/translate', {text => 'A literal name', languages => ['pt'], translations => \%plain});
is_deeply(\%plain, {pt => 'A literal name'}, 'ordinary text comes back unchanged in any language');
is(bytesToString($option), 'Save Service', 'asking for the other languages leaves the active one alone');
my @reload_warnings;
{
	local $SIG{__WARN__} = sub { push @reload_warnings, @_ };
	Plugins::reload('ROzaTranslator');
}
ok(!grep(/Subroutine .* redefined/, @reload_warnings), 'reloading does not warn about redefined subroutines');
write_settings('pt');
Plugins::reload('ROzaTranslator');
is(bytesToString($option), 'Serviço de Salvar', 'reloading reads updated plugin INI');
is($Globals::items_lut{2301}, 'Camisa de Algodão', 'reloading updates item names for the chosen language');
is($inventory_item->{name}, 'Camisa de Algodão', 'reloading refreshes the existing inventory item');
for my $case ([pt => 'Serviço de Salvar'], [es => 'Servicio de Guardar'], [en => 'Save Service']) {
	write_settings($case->[0]);
	Plugins::callHook('start3');
	is(bytesToString($option), $case->[1], "$case->[0] locale uses its own dictionary");
}
write_settings('pt', 'dictionaries');
Plugins::callHook('start3');
is(bytesToString($option), 'Serviço de Salvar', 'relative dictionary path is resolved from plugin folder');
write_settings('es', "$dir/dictionaries");
Plugins::callHook('start3');
is(bytesToString($option), 'Servicio de Guardar', 'absolute dictionary path is supported');
write_settings('invalid');
Plugins::callHook('start3');
is(bytesToString($option), 'Save Service', 'invalid locale falls back to English');
write_settings('pt', 'missing');
Plugins::callHook('start3');
is(bytesToString($option), $option, 'missing dictionary never reuses the previous locale');
ok(!Plugins::hasHook('ROzaTranslator/translate'), 'without an active dictionary nothing answers for other languages either');
write_settings('pt');
$Globals::masterServers{'Synthetic Zero'} = {serverType => 'ZeroAmericas'};
Plugins::callHook('start3');
is(bytesToString($option), 'Serviço de Salvar', 'legacy ZeroAmericas profile is supported');
open my $broken, '>:raw', "$dir/dictionaries/pt.json" or die $!;
print {$broken} '{invalid';
close $broken;
Plugins::callHook('start3');
is(bytesToString($option), $option, 'invalid JSON cannot retain translations from the prior load');
$Globals::masterServers{'Synthetic Zero'} = {serverType => 'ROla'};
Plugins::callHook('start3');
is($Globals::items_lut{2301}, 'original armor', 'changing server restores the original item table');
is($inventory_item->{name}, 'original armor', 'changing server restores the cached inventory name');
is(bytesToString($option), $option, 'other server profiles are untouched');
is(actor_name($actor), $actor, 'other server actor names are untouched');
$Globals::masterServers{'Synthetic Zero'} = {serverType => 'ROza'};
write_settings('en');
Plugins::callHook('start3');
open my $bad_es, '>:raw', "$dir/dictionaries/es.json" or die $!;
print {$bad_es} '{invalid';
close $bad_es;
my %partial;
Plugins::callHook('ROzaTranslator/translate', {text => $option, languages => [qw(en es)], translations => \%partial});
is_deeply(\%partial, {en => 'Save Service'}, 'a language whose dictionary cannot be read is skipped while the others still work');
$Globals::items_lut{2301} = 'changed by another component';
Plugins::unload('ROzaTranslator');
is($Globals::items_lut{2301}, 'changed by another component', 'unload preserves a later external item-table change');
ok(!Plugins::hasHook('bytesToString'), 'unloading removes the conversion hook');
ok(!Plugins::hasHook('ROzaTranslator/translate'), 'and the all-languages hook');
ok(!exists $INC{'JSON/PP.pm'}, 'the plugin never needed JSON::PP');
done_testing();
