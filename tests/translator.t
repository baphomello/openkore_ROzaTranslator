#!/usr/bin/env perl
use strict;
use warnings;
use utf8;
use FindBin qw($RealBin);
BEGIN { die "Set OPENKORE_ROOT to the OpenKore installation\n" unless $ENV{OPENKORE_ROOT}; }
use lib "$ENV{OPENKORE_ROOT}/src", "$ENV{OPENKORE_ROOT}/src/deps";
use Test::More;
use File::Temp qw(tempdir);
use File::Copy qw(copy);
use File::Path qw(make_path);
use JSON::PP ();
use I18N qw(bytesToString);
use Globals;
use Plugins;
use Actor;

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
	print {$fh} JSON::PP->new->utf8->encode({option => $pair->[1], actor => 'Kafra Employee', fmt => 'Hello {0}', part => 'Poring'});
	close $fh;
}
sub actor_name {
	my ($name) = @_;
	my $actor = Actor->new('NPC');
	$actor->{ID} = pack('V', 7);
	$actor->setName($name);
	return $actor->name;
}
my $actor = "\x1cactor\x1c";
my $option = "\x1coption\x1c";
my $existing = Actor->new('NPC');
$existing->{ID} = pack('V', 8);
$existing->setName($actor);
$Globals::npcsList = [$existing];
$Globals::config{master} = 'Synthetic Zero';
$Globals::masterServers{'Synthetic Zero'} = {serverType => 'ROza'};
$Globals::masterServer = {serverEncoding => 'Western'};
$Globals::config{rozaTranslatorLanguage} = 'pt';
Plugins::load("$dir/ROzaTranslator.pl");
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
my @reload_warnings;
{
	local $SIG{__WARN__} = sub { push @reload_warnings, @_ };
	Plugins::reload('ROzaTranslator');
}
ok(!grep(/Subroutine .* redefined/, @reload_warnings), 'reloading does not warn about redefined subroutines');
write_settings('pt');
Plugins::reload('ROzaTranslator');
is(bytesToString($option), 'Serviço de Salvar', 'reloading reads updated plugin INI');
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
is(bytesToString($option), $option, 'other server profiles are untouched');
is(actor_name($actor), $actor, 'other server actor names are untouched');
Plugins::unload('ROzaTranslator');
ok(!Plugins::hasHook('bytesToString'), 'unloading removes the conversion hook');
done_testing();
