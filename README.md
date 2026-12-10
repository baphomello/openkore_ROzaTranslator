# ROzaTranslator

**Read Ragnarok Zero Americas names and NPC conversations in OpenKore.**

ROzaTranslator resolves the localization keys used by the Zero Americas client
using dictionaries generated from that client's own language files. It supports
English, Brazilian Portuguese and Spanish, and works independently of X-Kore
mode. English is the default; select a language manually in OpenKore.

| | |
| --- | --- |
| **Translates** | Names, NPC dialogue, menu choices and other recognized localized strings |
| **Languages** | `en` English · `pt` Portuguese · `es` Spanish |
| **Server profiles** | `ROza` and `ZeroAmericas` |
| **X-Kore** | No client connection is required by the plugin |

## Requirements

- An OpenKore installation with a working Zero Americas server profile.
- Perl with `JSON::PP`, `MIME::Base64` and `Encode` available.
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

5. Optionally set the language in `control/config.txt`:

   ```text
   rozaTranslatorLanguage en
   ```

   Choose `en`, `pt` or `es`. An optional `rozaTranslatorDirectory` setting
   points to another directory containing the JSON files. The previous
   `rozaTranslateLanguage` and `rozaTranslateDirectory` settings are still
   recognized when the corresponding new setting is absent.

6. Start OpenKore, or load it in an existing session with
   `plugin load ROzaTranslator`. After changing a setting, restart OpenKore to
   refresh names already held in memory.

## Behavior and limits

Recognized keys are replaced after OpenKore decodes server text. Unknown keys
are left unchanged, as are ordinary names and messages without keys. A missing
or invalid dictionary disables translation until the file is fixed and the
plugin is reloaded. An unknown language setting selects English.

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
```

The tests use synthetic strings and temporary files. They do not need a live
client, credentials or the client-derived dictionaries.

## License

Licensed under the [GNU General Public License version 2](LICENSE), consistent
with OpenKore. Token handling builds on OpenKore's `LATAMTranslate` plugin,
which credits Rubim, UnknownXD and roxleopardo. The dictionary generator is
derived from OpenKore's `roza-actor-dictionary.pl`; retain the applicable
license when redistributing.
