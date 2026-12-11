# ROzaTranslator

**Read Ragnarok Zero Americas names and NPC conversations in OpenKore.**

The Zero Americas client sends many texts as localization keys, such as
`QQ0D` plus its arguments, and shows them through its own language files.
OpenKore has no such files, so without this plugin those texts appear as raw
keys glued to the words, for example `QQ0DAba-araEu sou um heroi!`.
ROzaTranslator turns the keys back into text using dictionaries that you
generate from your own client.

| | |
| --- | --- |
| **Translates** | Names, NPC dialogue, menu choices, item names and other recognized localized strings |
| **Languages** | `en` English · `pt` Portuguese · `es` Spanish (default `en`) |
| **Server type** | `ROza`; `ZeroAmericas` is supported for compatibility |
| **X-Kore** | Works in any mode; it never talks to the client |

## What you need

- OpenKore with a Zero Americas server profile (`ROza`). This plugin does not
  add the profile.
- The client's text files. They are in the client's archives, and neither they
  nor the generated dictionaries are distributed here.
- Perl 5.14 or later with `JSON::PP`, only to run the generator once. OpenKore's
  own bundled Perl may not include `JSON::PP`, so on Windows use a regular Perl
  such as Strawberry Perl. The plugin itself needs nothing extra: it reads the
  dictionaries with the `JSON::Tiny` that ships with OpenKore.

## 1. Install

From the OpenKore folder:

```sh
git clone https://github.com/baphomello/openkore_ROzaTranslator.git plugins/ROzaTranslator
```

To update it later: `git -C plugins/ROzaTranslator pull`.

## 2. Get the client's text files

This is the only step you do by hand. Open the client's archives (`.grf`) with
any GRF extraction tool and extract these two folders to a place of your
choice:

```text
data/i18n/sc/         every *.csv in it
data/i18n/glossary/   every *.csv in it
```

After extracting, you have two folders with `.csv` files. This project does not
include an extractor.

## 3. Generate the dictionaries

Set the three paths in the first lines, then paste the whole block. It creates
`en.json`, `pt.json` and `es.json` in the plugin's `dictionaries` folder, and
replaces them if they already exist.

**Windows (PowerShell):**

```powershell
$ok  = 'C:\openkore'
$sc  = 'C:\extracted\data\i18n\sc'
$glo = 'C:\extracted\data\i18n\glossary'

$plugin = "$ok\plugins\ROzaTranslator"
New-Item -ItemType Directory -Force "$plugin\dictionaries" | Out-Null
foreach ($lang in 'en', 'pt', 'es') {
    Remove-Item "$plugin\dictionaries\$lang.json" -ErrorAction SilentlyContinue
    perl "$plugin\tools\roza-dictionary.pl" --lang $lang --output "$plugin\dictionaries\$lang.json" $sc $glo
}
```

**Linux and macOS (sh):**

```sh
OK=~/openkore
SC=~/extracted/data/i18n/sc
GLO=~/extracted/data/i18n/glossary

DICT="$OK/plugins/ROzaTranslator/dictionaries"
mkdir -p "$DICT"
for lang in en pt es; do
  rm -f "$DICT/$lang.json"
  perl "$OK/plugins/ROzaTranslator/tools/roza-dictionary.pl" --lang "$lang" --output "$DICT/$lang.json" "$SC" "$GLO"
done
```

You should see `N translations written` three times. If you generated them on
another computer, copy the `dictionaries` folder into
`plugins/ROzaTranslator/` on the one that runs OpenKore.

The generator stops on invalid data instead of guessing, and it never
overwrites a file, which is why the blocks delete the old ones first. Run the
block again whenever the client's data changes.

## 4. Turn it on

1. If `control/sys.txt` has `loadPlugins 2`, add `ROzaTranslator` to
   `loadPlugins_list`. With `loadPlugins 1`, or no such line, every plugin
   loads and you need to do nothing.

2. Optional: pick another language. English is the default.

   ```sh
   cp plugins/ROzaTranslator/ROzaTranslator.example.ini plugins/ROzaTranslator/ROzaTranslator.ini
   ```

   On Windows PowerShell use `Copy-Item` with the same two paths. Then edit
   the file:

   ```ini
   [translator]
   language = en
   dictionary_directory = dictionaries
   ```

   `language` is `en`, `pt` or `es`. `dictionary_directory` is relative to the
   plugin folder, or an absolute path. An unknown language selects English.

3. Do not run it together with LATAMTranslate's `rozaTranslationFile` or
   `zeroAmericasTranslationFile`: both would translate the same strings. Turn
   those off there. If you used the earlier `ROzaTranslate` prototype, remove
   its entry from `loadPlugins_list`.

4. Start OpenKore. In a session that is already running, use
   `plugin load ROzaTranslator`, or `plugin reload ROzaTranslator` after
   changing the ini or the dictionaries.

## 5. Check that it works

The console shows one of these when the plugin loads:

| You see | It means | What to do |
| --- | --- | --- |
| `[ROzaTranslator] Loaded 12345 translations (en).` | Working. | Nothing. |
| `Cannot read dictionary for en; leaving tokens unchanged.` | `dictionaries/en.json` does not exist. | Do step 3. |
| `Invalid dictionary for en; leaving tokens unchanged.` | The file is not valid JSON. | Delete it and do step 3 again. |
| `Unknown language; using English.` | `language` in the ini is not `en`, `pt` or `es`. | Fix the ini. |
| Nothing from `[ROzaTranslator]` at all | The plugin did not load, or the `master` server in `config.txt` does not have `serverType ROza` (or `ZeroAmericas`), in which case it stays silent on purpose. | Check `loadPlugins_list`, that the file is `plugins/ROzaTranslator/ROzaTranslator.pl`, and the server type. |

If chat or NPC text shows keys glued to the words, like `QQ0DName text`, the
dictionary is not loaded. Check the line above. Actor names already seen may
keep their earlier text until they are seen again or OpenKore restarts.

## Item names (optional)

Item names use separate dictionaries, generated from the client's `System` item
tables with a tool that exports the `grfctl items` JSON catalog format. The
plugin does not bundle that tool or the data. With `grfctl` on `PATH`:

```sh
grfctl --client CLIENT_DIRECTORY items --version CLIENT_VERSION --locale en --table System/itemInfo_data.lub --table System/itemInfo_strings.lub --table System/iteminfo_enUS.lub --table System/iteminfo_f.lub > items-en-catalog.json
perl plugins/ROzaTranslator/tools/roza-item-dictionary.pl --lang en --input items-en-catalog.json --output plugins/ROzaTranslator/dictionaries/items-en.json
```

Keep the export's UTF-8 bytes when you redirect it. For Portuguese use
`--locale pt`, `iteminfo_ptBR.lub`, `--lang pt` and `items-pt.json`; for Spanish
`--locale es`, `iteminfo_es419.lub`, `--lang es` and `items-es.json`. Like the
text generator, it refuses to overwrite: delete the old `items-*.json` first.
Reload the plugin afterwards. Items missing from the dictionary keep the name
from OpenKore's own table.

## How it behaves

- Keys are replaced after OpenKore decodes the server text. Unknown keys and
  ordinary text are left unchanged.
- A missing or invalid dictionary turns translation off until you fix the file
  and reload.
- Item dictionaries replace the matching entries in OpenKore's item name table
  while the plugin is active, and refresh items already in the inventory, cart
  and storage when enough data is available. Unloading restores the entries
  that nothing else changed.
- Coverage differs by language: a key present in English may be missing in
  Portuguese or Spanish.
- It does not detect the game's own language, send game actions, fix unknown
  packet types or add a Zero Americas server profile.

It was tested in Zero Americas with an English Kafra conversation, including
menu selection. Other player names, every NPC and all X-Kore modes have not
been checked in a live session.

## Tests

Point `OPENKORE_ROOT` at an OpenKore folder and run:

```powershell
$env:OPENKORE_ROOT = 'C:\OpenKore'
perl tests/translator.t
perl tests/dictionary.t
perl tests/item-dictionary.t
```

They use synthetic strings and temporary files, so they need no client,
credentials or dictionaries.

## License

Licensed under the [GNU General Public License version 2](LICENSE), consistent
with OpenKore. Token handling builds on OpenKore's `LATAMTranslate` plugin,
which credits Rubim, UnknownXD and roxleopardo. The dictionary generator is
derived from OpenKore's `roza-actor-dictionary.pl`; retain the applicable
license when redistributing.
