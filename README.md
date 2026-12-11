# ROzaTranslator

**Read Ragnarok Zero Americas names and NPC conversations in OpenKore.**

ROzaTranslator resolves the localization keys used by the Zero Americas client
using dictionaries generated from that client's own language files. It supports
English, Brazilian Portuguese and Spanish, and works independently of X-Kore
mode. English is the default; select a language manually in OpenKore.

| | |
| --- | --- |
| **Translates** | Names, NPC dialogue, menu choices, item names and other recognized localized strings |
| **Languages** | `en` English · `pt` Portuguese · `es` Spanish |
| **Server type** | `ROza` (planned); `ZeroAmericas` is supported for compatibility |
| **X-Kore** | No client connection is required by the plugin |

## Requirements

- An OpenKore installation with a working Zero Americas server profile. The
  planned public profile will use the name `ROza`; this plugin does not supply
  that profile. The earlier `ZeroAmericas` server type remains supported for
  compatibility with existing setups.
- `MIME::Base64` and `Encode`, which OpenKore's runtime provides. The plugin reads
  its dictionaries with the `JSON::Tiny` that ships in OpenKore's `src/deps`, so
  it needs no other JSON module. The generator scripts under `tools/` run with an
  ordinary Perl and need `JSON::PP`, which Perl includes from version 5.14.
- The localization CSV assets from your own installed Zero Americas client.
  Client data and generated dictionaries are not distributed here.

## Quick start

1. Clone the plugin into OpenKore's `plugins` directory:

   ```sh
   cd openkore/plugins
   git clone https://github.com/baphomello/openkore_ROzaTranslator.git ROzaTranslator
   ```

2. Extract the installed client's `data/i18n/sc/*.csv` and
   `data/i18n/glossary/*.csv` assets with a tool compatible with your client
   archives. Place each group in its own directory. This project does not
   include an archive extractor.

3. Create `plugins/ROzaTranslator/dictionaries/`. From the OpenKore directory,
   replace the example paths below with your extracted asset directories and
   generate the desired dictionaries:

   ```text
   perl plugins/ROzaTranslator/tools/roza-dictionary.pl --lang en --output plugins/ROzaTranslator/dictionaries/en.json SC_DIRECTORY GLOSSARY_DIRECTORY
   perl plugins/ROzaTranslator/tools/roza-dictionary.pl --lang pt --output plugins/ROzaTranslator/dictionaries/pt.json SC_DIRECTORY GLOSSARY_DIRECTORY
   perl plugins/ROzaTranslator/tools/roza-dictionary.pl --lang es --output plugins/ROzaTranslator/dictionaries/es.json SC_DIRECTORY GLOSSARY_DIRECTORY
   ```

   The generator refuses to overwrite an existing output or silently resolve
   conflicting translations. Keep the files local and regenerate them when the
   client data changes.

4. If `control/sys.txt` has `loadPlugins 2`, add `ROzaTranslator` to
   `loadPlugins_list`. Remove the earlier `ROzaTranslate` entry if migrating
   from the prototype. Disable the older `rozaTranslationFile` and
   `zeroAmericasTranslationFile` integrations in LATAMTranslate so both
   plugins do not translate the same strings.

5. Copy `ROzaTranslator.example.ini` to `ROzaTranslator.ini` in the plugin
   directory, then choose a language:

   ```ini
   [translator]
   language = en
   dictionary_directory = dictionaries
   ```

   Choose `en`, `pt` or `es`. `dictionary_directory` can be an absolute path
   or a path relative to the plugin directory. Without an INI file, the plugin
   defaults to English and the `dictionaries` directory. If migrating from a
   previous version, move the language and dictionary directory from
   `control/config.txt` to this INI file; the old options are no longer read.

6. Start OpenKore, or load it in an existing session with
   `plugin load ROzaTranslator`. Apply INI changes with
   `plugin reload ROzaTranslator`. Previously translated actor names may
   retain the earlier language until they are observed again or OpenKore is
   restarted.

### Item names

Item names use optional dictionaries separate from the text dictionaries.
Generate them from your own client's local `System` item tables using a tool
that exports the `grfctl items` JSON catalog format; this plugin does not bundle
that exporter or the client's data. For example, in a shell with `grfctl` on
`PATH`, export the English catalog using the installed client's directory:

```sh
grfctl --client CLIENT_DIRECTORY items --version CLIENT_VERSION --locale en --table System/itemInfo_data.lub --table System/itemInfo_strings.lub --table System/iteminfo_enUS.lub --table System/iteminfo_f.lub > items-en-catalog.json
perl plugins/ROzaTranslator/tools/roza-item-dictionary.pl --lang en --input items-en-catalog.json --output plugins/ROzaTranslator/dictionaries/items-en.json
```

Use the appropriate shell redirection to preserve the export's UTF-8 bytes.
Repeat with `--locale pt`, `iteminfo_ptBR.lub`, `--lang pt` and
`items-pt.json`, and with `--locale es`, `iteminfo_es419.lub`, `--lang es`
and `items-es.json`. The generator refuses to overwrite an existing output.
Reload the plugin to apply an available item dictionary for the selected
language. Names unavailable in the dictionary retain the OpenKore table value.

## Behavior and limits

Recognized keys are replaced after OpenKore decodes server text. Unknown keys
are left unchanged, as are ordinary names and messages without keys. A missing
or invalid dictionary disables translation until the file is fixed and the
plugin is reloaded. An unknown language setting selects English.
Item dictionaries replace matching entries in OpenKore's item name table while
the plugin is active. Existing inventory, cart and storage items are refreshed
when sufficient item data is available. Removing the plugin restores entries
that have not since been changed by another component.

The game has different translation coverage for each language; a key available
in English may be missing in Portuguese or Spanish. The plugin does not detect
the game's selected language and does not send game actions. It does not fix
unknown packet types or add a Zero Americas server profile.

The prototype was tested in Zero Americas with an English Kafra conversation,
including menu selection. Other player names, every NPC and all X-Kore modes
have not yet been validated in a live session.

## Tests

Point `OPENKORE_ROOT` at the OpenKore installation and run:

```powershell
$env:OPENKORE_ROOT = 'C:\OpenKore'
perl tests/translator.t
perl tests/dictionary.t
perl tests/item-dictionary.t
```

The tests use synthetic strings and temporary files. They do not need a live
client, credentials or the client-derived dictionaries.

## License

Licensed under the [GNU General Public License version 2](LICENSE), consistent
with OpenKore. Token handling builds on OpenKore's `LATAMTranslate` plugin,
which credits Rubim, UnknownXD and roxleopardo. The dictionary generator is
derived from OpenKore's `roza-actor-dictionary.pl`; retain the applicable
license when redistributing.
