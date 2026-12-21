# Translations

A game ships in English plus every language listed in `project.godot` (`internationalization/locale/translations`).
The iOS export turns that list into the App Store's language list, so a language goes in the list only when its
strings are done. Players switch language the iOS way: iPhone Settings > the game > Language.

## Where the words live
- `addons/slip3/locale/`: the kit's own words (Settings, the store sheet, the ad card). Translated once in the
  template and synced into every game with the kit. Never edit them in a game.
- `locale/messages.pot`: the game's English words, rebuilt from the code. `locale/<lang>.po`: one per language.

## Day to day
```sh
python3 tools/i18n/i18n.py extract           # after changing text: rebuild messages.pot, merge into every .po
python3 tools/i18n/i18n.py check             # broken lines are errors; untranslated, long or unchanged lines are warnings
python3 tools/i18n/i18n.py check --release   # before submitting: untranslated lines are errors too
python3 tools/i18n/i18n.py add it            # start Italian: locale/it.po + the project list
python3 tools/i18n/i18n.py remove it         # stop shipping it (the file stays)
```
`tools/test.sh` runs `check` too.

What gets picked up: `tr()`, `tr_n()`, `Slip3Locale.t` / `.tn`, the first argument of the kit's `label`, `button`,
`link`, `heading` and `switch_row`, and `x.text = "..."` when the whole text is one literal (also either side of
`"A" if c else "B"`). Godot translates a node's text only when the whole text matches, so build joined text with
`tr()`:
```gdscript
label.text = tr("BEST %d") % best      # yes
label.text = "BEST " + str(best)       # no: "BEST 120" is never in the list
```
Text in a data table: end the line with `# i18n` (in a `{"key": value}` row only text keys such as name, title,
text, sub, desc, tip count). A name or a debug line that must stay English: `# no-i18n`.

Write a note for the translator as a `# ` line above the entry in `messages.pot`: it is kept when you re-extract
and copied into every language (say what a short word means, or that a `%d` is a count of shots).

A game that adds a language the kit hasn't got: `add <lang>` also makes `locale/<lang>_kit.po` with the kit's
words for the game to translate.

## Checking a language nobody on the team reads
A translation that nobody checks is a guess. Four checks, cheapest first:

1. `check`. Catches broken placeholders (`%d`, `%s`), missing line breaks, lines left in English and lines far
   longer than the English (likely to clip). Fix every error; a warning means "look at that screen".
2. Back-translation. `i18n.py sheet de` writes `tools/i18n/out/de_back.md`: the German lines alone, numbered, no
   English. Give it to a fresh chat (or a person) that has never seen the English and ask for a plain English
   line for each. Then `i18n.py compare de tools/i18n/out/de_back.md` puts English, German and the
   back-translation side by side. A row whose meaning changed (DONE came back as "FINISHED" is fine; "RESTORE"
   came back as "REPAIR" is not) gets a new translation.
3. Look at it. Run with `-- --lang=de` to start in German, or `-- --lang=pseudo` for stretched, accented text that
   shows every line still in English and every label that clips. Store screenshots in each language:
   `LOCALE=de` in `tools/store/` (read its README).
4. A native speaker. Before a language goes live in a market that matters, ask one to read the screenshots and
   the store listing. Ten minutes of their time beats any tool.

`tools/i18n/out/` is git-ignored.
