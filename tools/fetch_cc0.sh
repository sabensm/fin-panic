#!/bin/zsh
# Download only the third-party packs a game lists, into assets/third_party/<pack>/, and log them.
#   tools/fetch_cc0.sh my_manifest.json          (see tools/cc0_manifest.example.json)
#   FETCH_ROOT=/some/project tools/fetch_cc0.sh m.json   (default root: the repo this script lives in)
# Sources: Poly Haven API (HDRIs, textures) and direct zip URLs (Kenney, KayKit, Quaternius...).
# If a site needs a browser, the script prints the page link: drop the zip in art/source/incoming/ and re-run.
# Licence gate: CC0 only, unless the entry says "CC-BY..." and gives "credit" text.
# Idempotent: a pack whose folder already has files is skipped.
set -euo pipefail
[[ $# -eq 1 && -f $1 ]] || { echo "usage: tools/fetch_cc0.sh <manifest.json>"; exit 1; }
export FETCH_ROOT="${FETCH_ROOT:-${0:A:h:h}}"
export MANIFEST="${1:A}"
exec /usr/bin/env python3 -I - <<'PY'
import fnmatch, json, os, shutil, sys, tempfile, urllib.request, zipfile, datetime

ROOT = os.environ["FETCH_ROOT"]
UA = {"User-Agent": "slip3-fetch-cc0/1.0"}
TP = os.path.join(ROOT, "assets", "third_party")
INCOMING = os.path.join(ROOT, "art", "source", "incoming")
LEDGER = os.path.join(TP, "LICENSES.md")
today = datetime.date.today().isoformat()
problems = []

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return r.read()

def get_json(url):
    return json.loads(get(url))

def licence_ok(p):
    lic = str(p.get("license", "")).upper().replace(" ", "")
    if lic == "CC0" or lic.startswith("CC0-"):
        return "CC0"
    if lic.startswith("CC-BY") and p.get("credit"):
        return f"{p['license']} (credit: {p['credit']})"
    return None

def ledger_row(name, url, author, lic, files):
    if not os.path.exists(LEDGER):
        with open(LEDGER, "w") as f:
            f.write("# Third-party asset ledger\n\n| Asset | Source URL | Author | Licence | Date | Files |\n|---|---|---|---|---|---|\n")
    with open(LEDGER, "a") as f:
        f.write(f"| {name} | {url} | {author} | {lic} | {today} | {files} |\n")

def polyhaven(p, dest):
    aid = p["asset"]
    info = get_json(f"https://api.polyhaven.com/info/{aid}")
    files = get_json(f"https://api.polyhaven.com/files/{aid}")
    res = p.get("resolution", "1k")
    out = []
    if p.get("type", "hdri") == "hdri":
        fmt = p.get("format", "hdr")
        out.append(files["hdri"][res][fmt]["url"])
    else:
        fmt = p.get("format", "jpg")
        for m in p.get("maps", ["Diffuse", "nor_gl", "Rough"]):
            out.append(files[m][res][fmt]["url"])
    os.makedirs(dest, exist_ok=True)
    for u in out:
        with open(os.path.join(dest, os.path.basename(u)), "wb") as f:
            f.write(get(u))
    authors = ", ".join(info.get("authors", {}).keys()) or "Poly Haven"
    return f"https://polyhaven.com/a/{aid}", authors

def safe_extract(zpath, tmp):
    with zipfile.ZipFile(zpath) as z:
        for m in z.namelist():
            target = os.path.realpath(os.path.join(tmp, m))
            if not target.startswith(os.path.realpath(tmp) + os.sep) and target != os.path.realpath(tmp):
                raise ValueError(f"unsafe path in zip: {m}")
        z.extractall(tmp)

def zip_pack(p, dest):
    url = p.get("url", "")
    zname = p.get("zip_name") or os.path.basename(url.split("?")[0]) or f"{p['name']}.zip"
    local = os.path.join(INCOMING, zname)
    if not os.path.exists(local):
        if not url.startswith("http"):
            raise LookupError(f"no direct URL. Download from {p.get('page', '(no page given)')} and drop it at {local}")
        try:
            data = get(url)
        except Exception as e:
            raise LookupError(f"download blocked ({e}). Open {p.get('page', url)} in a browser and drop the zip at {local}")
        if data[:2] != b"PK":
            raise LookupError(f"{url} did not return a zip (site needs a browser?). Open {p.get('page', url)} and drop the zip at {local}")
        os.makedirs(INCOMING, exist_ok=True)
        with open(local, "wb") as f:
            f.write(data)
    keep = p.get("keep")
    if not keep:
        print(f"  warn: {p['name']} has no 'keep' globs; keeping every file")
        keep = ["*"]
    with tempfile.TemporaryDirectory() as tmp:
        safe_extract(local, tmp)
        n = 0
        for d, _, fs in os.walk(tmp):
            for fn in fs:
                rel = os.path.relpath(os.path.join(d, fn), tmp)
                if any(fnmatch.fnmatch(rel, g) for g in keep):
                    t = os.path.join(dest, rel)
                    os.makedirs(os.path.dirname(t), exist_ok=True)
                    shutil.copy2(os.path.join(d, fn), t)
                    n += 1
        if n == 0:
            raise LookupError(f"no files in {zname} matched keep={keep}")
    return p.get("page") or url or f"manual zip {zname}", p.get("author", "unknown")

manifest = json.load(open(os.environ["MANIFEST"]))
for p in manifest.get("packs", []):
    name = p.get("name", "?")
    if p.get("enabled", True) is False:
        print(f"skip  {name}: disabled in manifest")
        continue
    lic = licence_ok(p)
    if not lic:
        problems.append(f"{name}: refused, licence '{p.get('license')}' is not CC0 (CC-BY needs 'credit' text)")
        print("REFUSE", problems[-1]); continue
    dest = os.path.join(TP, name)
    if os.path.isdir(dest) and any(os.scandir(dest)):
        print(f"skip  {name}: {os.path.relpath(dest, ROOT)} already has files"); continue
    try:
        src, author = polyhaven(p, dest) if p.get("source") == "polyhaven" else zip_pack(p, dest)
    except LookupError as e:
        problems.append(f"{name}: {e}"); print("NEEDS YOU", problems[-1]); continue
    except Exception as e:
        shutil.rmtree(dest, ignore_errors=True)
        problems.append(f"{name}: failed: {e}"); print("FAIL ", problems[-1]); continue
    count = sum(len(fs) for _, _, fs in os.walk(dest))
    ledger_row(name, src, author, lic, f"assets/third_party/{name}/ ({count} files)")
    print(f"ok    {name}: {count} files, logged in LICENSES.md")

if problems:
    print("\nNot fetched:\n  " + "\n  ".join(problems)); sys.exit(2)
PY
