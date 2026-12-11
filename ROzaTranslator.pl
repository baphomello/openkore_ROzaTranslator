package ROzaTranslator;

use strict;
use warnings;
no warnings 'redefine';
use Globals;
use Plugins;
use File::Spec;
use JSON::Tiny ();
use Misc ();
use Log qw(message warning);

my $plugin_path = $Plugins::current_plugin_folder;
my ($active_hooks, %strings, %original_items, %applied_items);
my $token_pattern = qr{\x1c([^\x1c]*(?:\x1c[^\x1c]*\x1c[^\x1c]*)*)\x1c};

Plugins::register('ROzaTranslator', 'Translate Zero Americas localized strings.', \&unload);
my $hooks = Plugins::addHooks(['start3', \&load, undef]);
load();

# JSON::Tiny ships in OpenKore's src/deps; JSON::PP is missing from some of its
# runtimes. Returns the decoded data, or undef when the file is not valid JSON.
sub read_json {
	my ($fh) = @_;
	local $/;
	my $bytes = <$fh>;
	return eval { JSON::Tiny::decode_json(defined $bytes ? $bytes : '') };
}

sub load {
	Plugins::delHooks($active_hooks) if $active_hooks;
	undef $active_hooks;
	%strings = ();
	restore_items();
	return unless defined $config{master} && length $config{master};
	my $master = $masterServers{$config{master}};
	return unless $master && ($master->{serverType} || '') =~ /\A(?:ROza|ZeroAmericas)\z/;

	my $options = read_options();
	my $lang = lc($options->{language} || 'en');
	if ($lang !~ /\A(?:en|pt|es)\z/) {
		warning "[ROzaTranslator] Unknown language; using English.\n";
		$lang = 'en';
	}
	my $dir = $options->{dictionary_directory} || 'dictionaries';
	$dir = File::Spec->catdir($plugin_path, $dir) unless File::Spec->file_name_is_absolute($dir);
	my $file = "$dir/$lang.json";
	unless (open my $fh, '<:raw', $file) {
		warning "[ROzaTranslator] Cannot read dictionary for $lang; leaving tokens unchanged.\n";
		return;
	} else {
		my $data = read_json($fh);
		close $fh;
		unless (ref($data) eq 'HASH') {
			warning "[ROzaTranslator] Invalid dictionary for $lang; leaving tokens unchanged.\n";
			return;
		}
		%strings = map { $_ => $data->{$_} } grep { defined($data->{$_}) && !ref($data->{$_}) && length($data->{$_}) } keys %$data;
	}
	load_items("$dir/items-$lang.json", $lang);
	$active_hooks = Plugins::addHooks(
		['actor_setName', \&set_name, undef],
		['bytesToString', \&translate_bytes, undef],
		['pre/npc_talk_responses', \&translate_responses, undef],
	);
	for my $list ($playersList, $npcsList, $monstersList) {
		next unless $list;
		for my $actor (@$list) {
			next unless $actor && defined $actor->{name};
			next if translate_text($actor->{name}) eq $actor->{name};
			$actor->setName($actor->{name});
		}
	}
	message '[ROzaTranslator] Loaded '.scalar(keys %strings)." translations ($lang).\n", 'system';
}

sub load_items {
	my ($file, $lang) = @_;
	return unless -e $file;
	unless (open my $fh, '<:raw', $file) {
		warning "[ROzaTranslator] Cannot read item dictionary for $lang; leaving item names unchanged.\n";
		return;
	} else {
		my $data = read_json($fh);
		close $fh;
		unless (ref($data) eq 'HASH') {
			warning "[ROzaTranslator] Invalid item dictionary for $lang; leaving item names unchanged.\n";
			return;
		}
		for my $id (keys %$data) {
			next unless $id =~ /\A[1-9][0-9]*\z/ && defined($data->{$id}) && !ref($data->{$id}) && length($data->{$id});
			$original_items{$id} = [exists($items_lut{$id}), $items_lut{$id}];
			$items_lut{$id} = $data->{$id};
			$applied_items{$id} = $data->{$id};
		}
		refresh_items(\%applied_items);
		message '[ROzaTranslator] Loaded '.scalar(keys %applied_items)." item names ($lang).\n", 'system';
	}
}

sub restore_items {
	my %changed;
	for my $id (keys %applied_items) {
		next unless exists($items_lut{$id}) && defined($items_lut{$id}) && $items_lut{$id} eq $applied_items{$id};
		if ($original_items{$id}[0]) { $items_lut{$id} = $original_items{$id}[1] }
		else { delete $items_lut{$id} }
		$changed{$id} = 1;
	}
	%original_items = ();
	%applied_items = ();
	refresh_items(\%changed);
}

sub refresh_items {
	my ($changed) = @_;
	return unless $char && $masterServer;
	for my $method (qw(inventory cart storage)) {
		next unless $char->can($method);
		my $list = $char->$method();
		next unless $list;
		for my $item (@$list) {
			next unless $item && $item->can('setName') && defined($item->{nameID}) && exists($changed->{$item->{nameID}});
			next unless defined($item->{cards}) && length($item->{cards}) >= ($masterServer->{itemListType} ? 16 : 8);
			$item->setName(Misc::itemName($item));
		}
	}
}

sub read_options {
	my %options;
	my $path = File::Spec->catfile($plugin_path, 'ROzaTranslator.ini');
	return \%options unless -e $path;
	unless (open my $fh, '<:encoding(UTF-8)', $path) {
		warning "[ROzaTranslator] Cannot read ROzaTranslator.ini; using defaults.\n";
		return \%options;
	} else {
		my $active = 1;
		while (my $line = <$fh>) {
			$line =~ s/^\x{FEFF}// if $. == 1;
			next if $line =~ /^\s*(?:#|;|$)/;
			if ($line =~ /^\s*\[([^]]+)\]\s*$/) {
				$active = lc($1) eq 'translator';
				next;
			}
			next unless $active;
			if ($line =~ /^\s*(language|dictionary_directory)\s*=\s*(.*?)\s*$/) {
				$options{$1} = $2;
			} else {
				warning "[ROzaTranslator] Ignoring unrecognized configuration line.\n";
			}
		}
		close $fh;
	}
	return \%options;
}

sub translate_text {
	my ($text) = @_;
	return $text unless defined($text) && index($text, "\x1c") >= 0;
	$text =~ s/$token_pattern/translate_blob($1)/ge;
	return $text;
}

sub translate_blob {
	my ($blob) = @_;
	my @parts = split /\x1d|\x{2194}/, $blob, -1;
	my $key = shift @parts;
	return "\x1c$blob\x1c" unless exists $strings{$key};
	my $value = $strings{$key};
	for my $i (0 .. $#parts) {
		my $arg = translate_text($parts[$i]);
		$value =~ s/\{\Q$i\E\}/$arg/g;
	}
	return $value;
}

sub set_name {
	my (undef, $args) = @_;
	return unless defined $args->{new_name};
	my $name = translate_text($args->{new_name});
	return if $name eq $args->{new_name};
	$args->{new_name} = $name;
	$args->{return} = 1;
}

sub translate_bytes {
	my (undef, $args) = @_;
	return unless ref($args->{string}) eq 'SCALAR';
	${$args->{string}} = translate_text(${$args->{string}});
}

sub translate_responses {
	my (undef, $args) = @_;
	return unless ref($args->{responses}) eq 'ARRAY';
	for my $response (@{$args->{responses}}) {
		$response = translate_text($response);
	}
}

sub unload {
	Plugins::delHooks($hooks) if $hooks;
	Plugins::delHooks($active_hooks) if $active_hooks;
	%strings = ();
	restore_items();
}

1;
