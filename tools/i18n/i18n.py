#!/usr/bin/env python3
"""Translation lists for a Slip3 game: find the words, keep the .po files in step, check them.

usage (from the repo root):
  python3 tools/i18n/i18n.py extract          the game's words -> locale/messages.pot, merged into locale/*.po
  python3 tools/i18n/i18n.py extract --kit    the kit's words  -> addons/slip3/locale/ (in the template only)
  python3 tools/i18n/i18n.py check            every listed language: broken lines are errors, untranslated ones warnings
  python3 tools/i18n/i18n.py check --release  the same, and untranslated lines are errors too (run before submitting)
  python3 tools/i18n/i18n.py add <lang>       start a language (de, pt_BR, ja...): its .po files + project.godot
  python3 tools/i18n/i18n.py add <lang> --kit in the template: start the kit's own file for it too
  python3 tools/i18n/i18n.py remove <lang>    stop shipping a language (its files stay)
  python3 tools/i18n/i18n.py sheet <lang>     the translations alone, numbered, for a blind back-translation
  python3 tools/i18n/i18n.py compare <lang> <back.md>   English beside the back-translation, line by line

What counts as text to translate (the rest of the code is left alone):
  tr("..."), tr_n, atr, Slip3Locale.t / .tn, TranslationServer.translate
  the first argument of Slip3Ui label / button / link / heading / switch_row, when it is a literal
  x.text / tooltip_text / placeholder_text = "..." (a whole literal), and the same in .tscn files
     Godot translates a node's text only when the whole text matches, so build joined text with tr():
     label.text = tr("Score: %d") % score    (not "Score: " + str(score))
  every literal on a line that ends with `# i18n` (in a {"key": value} row: only name/title/text/head/sub/... values)
A line with `# no-i18n` is skipped. Strings with no letters ("...", "%d", "  ") are skipped.
Read tools/i18n/README.md for how to get translations right when nobody on the team reads the language.
No dependencies beyond Python 3.
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
KIT_DIR = "addons/slip3"
KIT_LOCALE = "addons/slip3/locale"
GAME_LOCALE = "locale"
SKIP_DIRS = {".godot", ".git", "build", "tools", "debug", "art", "addons", "ios", "node_modules"}
TEXT_KEYS = {"name", "title", "text", "label", "head", "headline", "sub", "subtitle", "desc", "description",
             "tip", "body", "line", "caption", "button", "message"}
PLURAL_FORMS = {
    "ja": "nplurals=1; plural=0;", "ko": "nplurals=1; plural=0;", "zh": "nplurals=1; plural=0;",
    "fr": "nplurals=2; plural=(n > 1);", "pt": "nplurals=2; plural=(n > 1);",
}
CJK = ("ja", "ko", "zh")

# --- GDScript / .tscn scanning ---------------------------------------------------------------------------------

STR = r'"(?:[^"\\\n]|\\.)*"'
CALL1 = re.compile(r'(?<![\w.])(?:tr|atr|Slip3Locale\.t|TranslationServer\.translate)\(\s*(' + STR + r')(?:\s*,\s*(' + STR + r'))?')
CALLN = re.compile(r'(?<![\w.])(?:tr_n|Slip3Locale\.tn)\(\s*(' + STR + r')\s*,\s*(' + STR + r')')
UI = re.compile(r'(?<![\w])(?:Slip3Ui\.)?(?:label|button|link|heading|switch_row|_link_row)\(\s*(' + STR + r')')
ASSIGN = re.compile(r'\.(?:text|tooltip_text|placeholder_text)\s*=\s*(.*)$')
TSCN = re.compile(r'^(?:text|tooltip_text|placeholder_text) = ("(?:[^"\\]|\\.)*")', re.M | re.S)
LIT = re.compile(r'(?<![&^\w])' + STR)
KEYED = re.compile(r'"(\w+)"\s*:\s*(' + STR + r')')


def unquote(lit):
    s = lit[1:-1]
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\", "'": "'"}.get(n, "\\" + n))
            i += 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def wordy(text):
    bare = re.sub(r"%[-+ 0-9.]*[a-zA-Z%]|\{\w*\}", "", text)
    return any(ch.isalpha() for ch in bare)


def code_part(line):
    """The line without its trailing comment (a # outside a string)."""
    q = None
    i = 0
    while i < len(line):
        c = line[i]
        if q:
            if c == "\\":
                i += 1
            elif c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == "#":
            return line[:i], line[i:]
        i += 1
    return line, ""


def scan_gd(path, rel, found):
    for n, raw in enumerate(open(path, encoding="utf-8"), 1):
        code, comment = code_part(raw.rstrip("\n"))
        if not code.strip() or "no-i18n" in comment:
            continue
        hits = []  # (msgid, plural, ctx)
        for m in CALL1.finditer(code):
            hits.append((unquote(m.group(1)), None, unquote(m.group(2)) if m.group(2) else ""))
        for m in CALLN.finditer(code):
            hits.append((unquote(m.group(1)), unquote(m.group(2)), ""))
        for m in UI.finditer(code):
            hits.append((unquote(m.group(1)), None, ""))
        a = ASSIGN.search(code)
        if a:  # only a whole literal (or a whole literal on either side of `x if c else y`): joined text never matches
            rhs = a.group(1).strip()
            branches = re.split(r"\s+if\s+.*?\s+else\s+", rhs, maxsplit=1) if " else " in rhs else [rhs]
            hits += [(unquote(b.strip()), None, "") for b in branches if re.fullmatch(STR, b.strip())]
        if re.search(r"#\s*i18n\b", comment):
            keyed = KEYED.findall(code)
            if keyed:
                hits += [(unquote(v), None, "") for k, v in keyed if k in TEXT_KEYS]
            else:
                hits += [(unquote(x), None, "") for x in LIT.findall(code)]
        for msgid, plural, ctx in hits:
            if wordy(msgid):
                add_entry(found, msgid, plural, ctx, f"{rel}:{n}")


def scan_tscn(path, rel, found):
    text = open(path, encoding="utf-8").read()
    for m in TSCN.finditer(text):
        msgid = unquote(m.group(1))
        if wordy(msgid):
            add_entry(found, msgid, None, "", f"{rel}:{text.count(chr(10), 0, m.start()) + 1}")


def add_entry(found, msgid, plural, ctx, ref):
    key = (ctx, msgid)
    e = found.setdefault(key, {"ctx": ctx, "id": msgid, "plural": plural, "refs": [], "str": [""], "comments": []})
    if plural and not e["plural"]:
        e["plural"] = plural
    if ref not in e["refs"]:
        e["refs"].append(ref)


def sources(kit):
    out = []
    if kit:
        for d, dirs, files in os.walk(os.path.join(ROOT, KIT_DIR)):
            dirs[:] = sorted(x for x in dirs if x != "tests")
            out += [os.path.join(d, f) for f in sorted(files) if f.endswith((".gd", ".tscn"))]
    else:
        for d, dirs, files in os.walk(ROOT):
            dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS and not x.startswith("."))
            out += [os.path.join(d, f) for f in sorted(files) if f.endswith((".gd", ".tscn"))]
    return out


def extract_entries(kit):
    found = {}
    for p in sources(kit):
        rel = os.path.relpath(p, ROOT)
        (scan_gd if p.endswith(".gd") else scan_tscn)(p, rel, found)
    return found

# --- .po files --------------------------------------------------------------------------------------------------


def po_unquote(s):
    return unquote(s.strip())


def read_po(path):
    """{(ctx, id): entry} plus the header text. Obsolete (#~) entries are dropped."""
    entries, header = {}, ""
    cur, field = None, None

    def flush():
        nonlocal header
        if cur is None:
            return
        if cur["id"] == "" and cur["ctx"] == "":
            header = cur["str"][0]
        else:
            entries[(cur["ctx"], cur["id"])] = cur

    for raw in open(path, encoding="utf-8"):
        line = raw.rstrip("\n")
        if not line.strip():
            flush()
            cur, field = None, None
            continue
        if line.startswith("#~"):
            continue
        if line.startswith("#"):
            if cur is not None and field is not None:
                flush()
                cur, field = None, None
            cur = cur or {"ctx": "", "id": "", "plural": None, "refs": [], "str": [""], "comments": []}
            if line.startswith("#:"):
                cur["refs"] += line[2:].split()
            elif line.startswith("# ") or line == "#":
                cur["comments"].append(line[2:])
            continue
        m = re.match(r'(msgctxt|msgid_plural|msgid|msgstr(?:\[(\d+)\])?)\s+(".*")$', line)
        if m:
            if cur is not None and field is not None and m.group(1) in ("msgctxt",) or (
                    cur is not None and m.group(1) == "msgid" and field not in (None, "ctx")):
                flush()
                cur = None
            cur = cur or {"ctx": "", "id": "", "plural": None, "refs": [], "str": [""], "comments": []}
            kind, idx, val = m.group(1), m.group(2), po_unquote(m.group(3))
            if kind == "msgctxt":
                field, cur["ctx"] = "ctx", val
            elif kind == "msgid":
                field, cur["id"] = "id", val
            elif kind == "msgid_plural":
                field, cur["plural"] = "plural", val
            else:
                i = int(idx) if idx is not None else 0
                while len(cur["str"]) <= i:
                    cur["str"].append("")
                cur["str"][i] = val
                field = ("str", i)
            continue
        if line.startswith('"') and cur is not None:
            val = po_unquote(line)
            if field == "ctx":
                cur["ctx"] += val
            elif field == "id":
                cur["id"] += val
            elif field == "plural":
                cur["plural"] += val
            elif isinstance(field, tuple):
                cur["str"][field[1]] += val
    flush()
    return entries, header


def po_quote(s):
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("\t", "\\t")
    if "\n" not in s or s == "\n":
        return '"' + s.replace("\n", "\\n") + '"'
    parts = s.split("\n")
    lines = ['""'] + ['"' + p + '\\n"' for p in parts[:-1]]
    if parts[-1]:
        lines.append('"' + parts[-1] + '"')
    return "\n".join(lines)


def header_for(lang):
    # No creation date: a rerun that finds the same words leaves the files untouched (clean diffs).
    h = "Project-Id-Version: \nMIME-Version: 1.0\nContent-Type: text/plain; charset=UTF-8\n" \
        "Content-Transfer-Encoding: 8bit\n"
    if lang:
        base = lang.split("_")[0]
        h += "Language: %s\nPlural-Forms: %s\n" % (lang, PLURAL_FORMS.get(lang, PLURAL_FORMS.get(base, "nplurals=2; plural=(n != 1);")))
    return h


def nplurals(lang):
    base = (lang or "").split("_")[0]
    return 1 if base in CJK else 2


def write_po(path, entries, header, lang=None, obsolete=()):
    out = ['msgid ""', "msgstr " + po_quote(header), ""]
    for e in sorted(entries.values(), key=lambda e: (e["refs"][0] if e["refs"] else "~", e["ctx"], e["id"])):
        out += ["# " + c if c else "#" for c in e["comments"]]
        if e["refs"]:
            out.append("#: " + " ".join(e["refs"]))
        if e["ctx"]:
            out.append("msgctxt " + po_quote(e["ctx"]))
        out.append("msgid " + po_quote(e["id"]))
        if e["plural"]:
            out.append("msgid_plural " + po_quote(e["plural"]))
            n = nplurals(lang) if lang else 2
            strs = (e["str"] + [""] * n)[:n]
            out += ["msgstr[%d] %s" % (i, po_quote(s)) for i, s in enumerate(strs)]
        else:
            out.append("msgstr " + po_quote(e["str"][0] if e["str"] else ""))
        out.append("")
    for e in obsolete:
        if e["ctx"]:
            out.append("#~ msgctxt " + po_quote(e["ctx"]).replace("\n", "\n#~ "))
        out.append("#~ msgid " + po_quote(e["id"]).replace("\n", "\n#~ "))
        out.append("#~ msgstr " + po_quote(e["str"][0] if e["str"] else "").replace("\n", "\n#~ "))
        out.append("")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(out).rstrip("\n") + "\n")


def lang_of(path, header=None):
    if header is None:
        header = read_po(path)[1]
    m = re.search(r"^Language:\s*(\S+)", header, re.M)
    return m.group(1) if m else os.path.basename(path).split(".")[0].replace("_kit", "")


def merge(pot_entries, po_path):
    """Bring one .po in step with the list: new lines empty, gone lines kept as #~ (obsolete) at the end."""
    old, header = read_po(po_path) if os.path.exists(po_path) else ({}, "")
    lang = lang_of(po_path, header) if header else os.path.basename(po_path).split(".")[0]
    new = {}
    for key, e in pot_entries.items():
        o = old.get(key)
        new[key] = dict(e, str=list(o["str"]) if o else [""], comments=e["comments"] or (o["comments"] if o else []))
    gone = [o for k, o in old.items() if k not in pot_entries and any(o["str"])]
    write_po(po_path, new, header or header_for(lang), lang, gone)
    return sum(1 for e in new.values() if not all(e["str"]))

# --- project.godot ----------------------------------------------------------------------------------------------


def project_translations():
    text = open(os.path.join(ROOT, "project.godot"), encoding="utf-8").read()
    m = re.search(r'^locale/translations=PackedStringArray\((.*?)\)', text, re.M)
    return re.findall(r'"res://([^"]+)"', m.group(1)) if m else []


def set_project_translations(paths):
    p = os.path.join(ROOT, "project.godot")
    text = open(p, encoding="utf-8").read()
    line = "locale/translations=PackedStringArray(%s)" % ", ".join('"res://%s"' % x for x in paths)
    if re.search(r"^locale/translations=", text, re.M):
        text = re.sub(r"^locale/translations=.*$", line, text, flags=re.M)
    elif "[internationalization]" in text:
        text = text.replace("[internationalization]\n", "[internationalization]\n\n" + line + "\n", 1)
    else:  # a new section, where Godot's editor would put it (sections are kept in name order)
        block = "[internationalization]\n\n" + line + '\nlocale/fallback="en"\n\n'
        later = [m.start() for m in re.finditer(r"^\[(\w+)\]", text, re.M) if m.group(1) > "internationalization"]
        text = text[:later[0]] + block + text[later[0]:] if later else text.rstrip("\n") + "\n\n" + block.rstrip("\n") + "\n"
    open(p, "w", encoding="utf-8").write(text)

# --- commands ---------------------------------------------------------------------------------------------------


def cmd_extract(kit):
    loc = KIT_LOCALE if kit else GAME_LOCALE
    entries = extract_entries(kit)
    pot_path = os.path.join(ROOT, loc, "messages.pot")
    if os.path.exists(pot_path):  # notes for translators ("# ..." lines) written into the list are kept
        for key, e in read_po(pot_path)[0].items():
            if key in entries:
                entries[key]["comments"] = e["comments"]
    write_po(pot_path, entries, header_for(None))
    print(f"{loc}/messages.pot: {len(entries)} lines")
    targets = [f for f in sorted(os.listdir(os.path.join(ROOT, loc))) if f.endswith(".po")]
    for f in targets:
        if not kit and f.endswith("_kit.po"):
            continue
        todo = merge(entries, os.path.join(ROOT, loc, f))
        print(f"  {f}: {todo} to translate" if todo else f"  {f}: complete")
    if not kit:  # the game's own copies of the kit's words, for languages the kit lacks
        kit_pot = os.path.join(ROOT, KIT_LOCALE, "messages.pot")
        if os.path.exists(kit_pot):
            kit_entries = read_po(kit_pot)[0]
            for f in targets:
                if f.endswith("_kit.po"):
                    todo = merge(kit_entries, os.path.join(ROOT, loc, f))
                    print(f"  {f}: {todo} to translate" if todo else f"  {f}: complete")


PH = re.compile(r"%[-+ 0-9.]*[a-zA-Z]|\{\w*\}")


def width(s):
    return sum(2 if ord(c) > 0x2E80 else 1 for c in s)


def check_po(path, pot, errors, warnings, release):
    rel = os.path.relpath(path, ROOT)
    entries, header = read_po(path)
    lang = lang_of(path, header)
    base = lang.split("_")[0]
    if not re.search(r"^Language:", header, re.M):
        errors.append(f"{rel}: no Language: line in the header (Godot reads the language from it)")
    for key, src in pot.items():
        e = entries.get(key)
        where = f"{rel}: {src['id']!r}"
        if e is None or not all(e["str"]):
            # While building, a new line shows in English; before release it is an error.
            (errors if release else warnings).append(f"{where}: not translated")
            continue
        for s in e["str"]:
            if sorted(PH.findall(s)) != sorted(PH.findall(src["id"])):
                errors.append(f"{where}: placeholders {PH.findall(src['id'])} became {PH.findall(s)} in {s!r}")
            if s.count("\n") != src["id"].count("\n"):
                warnings.append(f"{where}: {src['id'].count(chr(10))} line breaks in English, {s.count(chr(10))} in {s!r}")
            limit = max(width(src["id"]) * (1.8 if base in CJK else 1.6), width(src["id"]) + 10)
            if width(s) > limit:
                warnings.append(f"{where}: {s!r} is much longer than the English; check it fits on screen")
            if s == src["id"] and len(src["id"]) > 10 and base not in CJK:
                warnings.append(f"{where}: same as the English (fine for a name; otherwise translate it)")
    for key in entries:
        if key not in pot:
            warnings.append(f"{rel}: {key[1]!r} is no longer in the code (run extract)")


def cmd_check(release):
    errors, warnings = [], []
    kit_pot_path = os.path.join(ROOT, KIT_LOCALE, "messages.pot")
    game_pot_path = os.path.join(ROOT, GAME_LOCALE, "messages.pot")
    kit_pot = read_po(kit_pot_path)[0] if os.path.exists(kit_pot_path) else {}
    game_pot = read_po(game_pot_path)[0] if os.path.exists(game_pot_path) else {}
    fresh = extract_entries(False)
    stale = set(fresh) ^ set(game_pot)
    if stale:
        (errors if release else warnings).append(f"{GAME_LOCALE}/messages.pot is behind the code ({len(stale)} lines differ): run extract")
    listed = project_translations()
    langs = {}
    for rel in listed:
        p = os.path.join(ROOT, rel)
        if not os.path.exists(p):
            errors.append(f"project.godot lists {rel}, which does not exist")
            continue
        langs.setdefault(lang_of(p), []).append(rel)
        if rel.startswith(KIT_LOCALE) or rel.endswith("_kit.po"):
            check_po(p, kit_pot, errors, warnings, release)
        else:
            check_po(p, game_pot, errors, warnings, release)
    for lang, files in sorted(langs.items()):
        has_kit = any(f.startswith(KIT_LOCALE) or f.endswith("_kit.po") for f in files)
        has_game = any(not (f.startswith(KIT_LOCALE) or f.endswith("_kit.po")) for f in files)
        if not has_kit:
            errors.append(f"{lang}: the kit's words (Settings, store) have no translation listed: i18n.py add {lang}")
        if not has_game:
            errors.append(f"{lang}: the game's words have no translation listed: i18n.py add {lang}")
    for w in warnings:
        print("warn  " + w)
    for e in errors:
        print("ERROR " + e)
    print(f"languages: en {' '.join(sorted(langs))} · {len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors else 0


def cmd_add(lang, kit=False):
    if not re.fullmatch(r"[a-z]{2,3}(_[A-Z]{2}|_\d{3}|_[A-Z][a-z]{3})?", lang):
        sys.exit(f"{lang!r}: use a locale code like de, fr, pt_BR, es_419, zh_Hans")
    listed = project_translations()
    game_po = f"{GAME_LOCALE}/{lang}.po"
    kit_po = f"{KIT_LOCALE}/{lang}.po"
    game_pot = os.path.join(ROOT, GAME_LOCALE, "messages.pot")
    merge(read_po(game_pot)[0] if os.path.exists(game_pot) else extract_entries(False), os.path.join(ROOT, game_po))
    if kit:  # the template itself: the kit's own file
        merge(read_po(os.path.join(ROOT, KIT_LOCALE, "messages.pot"))[0], os.path.join(ROOT, kit_po))
    elif not os.path.exists(os.path.join(ROOT, kit_po)):
        # The kit folder is replaced whole by sync.sh, so a game keeps its own copy of the kit's words.
        kit_po = f"{GAME_LOCALE}/{lang}_kit.po"
        merge(read_po(os.path.join(ROOT, KIT_LOCALE, "messages.pot"))[0], os.path.join(ROOT, kit_po))
        print(f"the kit has no {lang} yet: its words go in {kit_po} (send the finished file back to the template)")
    for p in (kit_po, game_po):
        if p not in listed:
            listed.append(p)
    set_project_translations(listed)
    print(f"added {lang}: translate {game_po} and {kit_po}, then run check. Listed in project.godot, so the App Store")
    print("will offer the game in this language from the next build: don't ship it until check passes.")


def cmd_remove(lang):
    listed = project_translations()
    keep = [p for p in listed if not (os.path.exists(os.path.join(ROOT, p)) and lang_of(os.path.join(ROOT, p)) == lang)]
    set_project_translations(keep)
    print(f"{lang} is off the list ({len(listed) - len(keep)} files): the next build no longer offers it. "
          f"Its .po files stay in locale/ for later.")


def cmd_sheet(lang):
    rows = []
    for rel in project_translations():
        p = os.path.join(ROOT, rel)
        if os.path.exists(p) and lang_of(p) == lang:
            for e in read_po(p)[0].values():
                rows += [s for s in e["str"] if s]
    out = os.path.join(ROOT, "tools/i18n/out", f"{lang}_back.md")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        f.write(f"Translate each numbered line into plain English, as literally as you can. Keep the numbers.\n"
                f"Don't guess what the original English was; write what this line says.\n\n")
        for i, s in enumerate(rows, 1):
            f.write(f"{i}. {s.replace(chr(10), ' / ')}\n")
    print(f"{os.path.relpath(out, ROOT)}: {len(rows)} lines. Give it to someone (or a fresh AI chat) that has not "
          f"seen the English, then: i18n.py compare {lang} <their answers>")


def cmd_compare(lang, back_path):
    pairs = []
    for rel in project_translations():
        p = os.path.join(ROOT, rel)
        if os.path.exists(p) and lang_of(p) == lang:
            for e in read_po(p)[0].values():
                pairs += [(e["id"] if i == 0 else e["plural"], s) for i, s in enumerate(e["str"]) if s]
    back = {}
    for line in open(back_path, encoding="utf-8"):
        m = re.match(r"\s*(\d+)[.)]\s*(.*)", line)
        if m:
            back[int(m.group(1))] = m.group(2).strip()
    print(f"| # | English | {lang} | back to English |\n|---|---|---|---|")
    for i, (src, s) in enumerate(pairs, 1):
        print(f"| {i} | {src.replace(chr(10), ' / ')} | {s.replace(chr(10), ' / ')} | {back.get(i, '(missing)')} |")


def main(argv):
    if not argv:
        print(__doc__)
        return 1
    cmd = argv[0]
    if cmd == "extract":
        cmd_extract("--kit" in argv)
    elif cmd == "check":
        return cmd_check("--release" in argv)
    elif cmd == "add" and len([a for a in argv if not a.startswith("--")]) == 2:
        cmd_add([a for a in argv[1:] if not a.startswith("--")][0], "--kit" in argv)
    elif cmd == "remove" and len(argv) == 2:
        cmd_remove(argv[1])
    elif cmd == "sheet" and len(argv) == 2:
        cmd_sheet(argv[1])
    elif cmd == "compare" and len(argv) == 3:
        cmd_compare(argv[1], argv[2])
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
