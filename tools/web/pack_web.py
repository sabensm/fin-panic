#!/usr/bin/env python3
"""Make Godot's web export fit a static host that serves only web file types, each under 32 MiB (claude.ai artifacts).

The engine (index.wasm, ~39 MB) and the game data (index.pck) are gzipped and stored as base64 inside two script
files (index.wasm.js, index.pck.js). A small script in index.html answers Godot's fetch of index.wasm / index.pck
from those, unpacking them in the browser with DecompressionStream. Any other host can serve build/web as Godot
exported it; this step is only for hosts with these limits.
    godot --headless --path . --export-release "Web" build/web/index.html
    python3 tools/web/pack_web.py build/web        (writes build/web_packed/)
"""
import base64, gzip, os, shutil, sys

SHIM = r"""<meta name="claude:search" content="Chomp Chase is a one-thumb arcade swimming game: swim as far as you can while goofy cartoon sharks chase you one at a time, and rest on little islands to refill your stamina. Drag to steer, flick up to dash. An endless runner played top-down on bright tropical water.">
<script>window.FP_DATA = {};</script>
<script src="index.wasm.js"></script>
<script src="index.pck.js"></script>
<script>
(function () {
  const realFetch = window.fetch.bind(window);
  function bytes(b64) {
    const s = atob(b64);
    const out = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
    return out;
  }
  window.fetch = async function (input, init) {
    const url = typeof input === 'string' ? input : input.url;
    const m = /(index\.(wasm|pck))(\?|$)/.exec(url);
    if (m && window.FP_DATA[m[1]]) {
      const packed = bytes(window.FP_DATA[m[1]]);
      const body = new Blob([packed]).stream().pipeThrough(new DecompressionStream('gzip'));
      const type = m[2] === 'wasm' ? 'application/wasm' : 'application/octet-stream';
      return new Response(body, { status: 200, headers: { 'Content-Type': type } });
    }
    return realFetch(input, init);
  };
})();
</script>
"""

src = sys.argv[1] if len(sys.argv) > 1 else "build/web"
dst = src.rstrip("/") + "_packed"
if os.path.isdir(dst):
    shutil.rmtree(dst)
os.makedirs(dst)
for name in os.listdir(src):
    if name.endswith((".wasm", ".pck", ".import")):
        continue
    shutil.copy(os.path.join(src, name), os.path.join(dst, name))
for name in ("index.wasm", "index.pck"):
    raw = open(os.path.join(src, name), "rb").read()
    b64 = base64.b64encode(gzip.compress(raw, 9)).decode("ascii")
    with open(os.path.join(dst, name + ".js"), "w") as f:
        f.write('window.FP_DATA["%s"] = "%s";\n' % (name, b64))
    print(name, len(raw), "->", os.path.getsize(os.path.join(dst, name + ".js")))
html_path = os.path.join(dst, "index.html")
html = open(html_path, encoding="utf-8").read()
html = html.replace('<script src="index.js"></script>', SHIM + '<script src="index.js"></script>', 1)
open(html_path, "w", encoding="utf-8").write(html)
