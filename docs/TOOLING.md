# Tooling

Recorded 2026-11-22 on Mike's Mac (Apple Silicon, macOS 27). Re-check with `tools/smoke_test.sh`.

| Tool | Version | Install | Notes |
|---|---|---|---|
| Homebrew | present | — | `/opt/homebrew` |
| uv / uvx | 0.13.1 | `brew install uv` | runs the Blender MCP server |
| Node | 20.18.1 (`node@20`, keg-only) | brew | `npx` runs the Godot MCP. Unversioned `node` formula not installed; `.mcp.json` uses the node@20 path. |
| gh | 2.83.2 | `brew install gh` | logged in as `sabensm` |
| git-lfs | 3.8.1 | `brew install git-lfs` + `git lfs install` | see `.gitattributes` |
| Blender | 5.3.0 | `brew install --cask blender` | add-on minimum is 3.0 |
| Godot | 4.7.2.stable | `brew install --cask godot` | ≥4.7, so Godot AI is an option |
| MCP for Blender | 2.3.1 (PyPI `mcp-for-blender`) | `uvx mcp-for-blender install-addon --addons-dir ~/Library/Application\ Support/Blender/5.3/scripts/addons` | add-on file `blender_mcp.py`; socket `localhost:9876` |
| Godot MCP | `@coding-solo/godot-mcp` 0.1.1 (npm) | via `npx -y` | stdio server |

## MCP servers (`.mcp.json`, project scope)
- `blender`: `uvx mcp-for-blender`, telemetry off. Talks to the add-on's socket in Blender. **Localhost only; never change the host.** Commit before every Blender/MCP session.
- `godot`: `npx -y @coding-solo/godot-mcp`, `GODOT_PATH=/Applications/Godot.app/Contents/MacOS/Godot`.
- Commands use absolute paths (`/opt/homebrew/bin/uvx`, `/opt/homebrew/opt/node@20/bin/npx`) because GUI apps don't inherit the shell PATH. Update them if Homebrew or the Node version moves.
- Claude Code reads `.mcp.json` and asks to approve the servers on first launch in the folder. Grok Build also picks up a project `.mcp.json`.
- **Godot AI (hi-godot) is optional**, per project, Godot 4.7+ only: AssetLib → "Godot AI" → install, enable the plugin, then use its dock's **Configure → Claude Code** (and Grok). Don't hand-type its URL into `.mcp.json`.
- Blender add-on bootstrap note: Blender had never been launched, so `uvx mcp-for-blender install-addon` found no addons folder; it was installed with `--addons-dir` into the 5.3 user folder. After a Blender major/minor upgrade, re-run it with the new version folder (or `uvx mcp-for-blender update`).

## Engine defaults (`UNTESTED default, profile on device` unless marked measured)
Godot config/resource files use `;` comments; a `#` there makes Godot silently drop every later setting. The editor strips comments from `project.godot` when it re-saves, so this list is the durable record.

| Setting | Value | File |
|---|---|---|
| Renderer | `mobile` (+ `.mobile` override) | project.godot |
| MSAA 3D | off (`msaa_3d=0`), measured: Golf Gone Far `docs/ios-perf.md` | project.godot |
| Refresh rate | 60 Hz (`window/ios/allow_high_refresh_rate=false`), measured: Golf Gone Far `docs/ios-perf.md` | project.godot |
| Orientation | portrait, 720×1280 base, `canvas_items` + `expand` | project.godot |
| Physics ticks | 60 | project.godot |
| Default environment | `res://default_env.tres` | project.godot |
| Tonemap | AgX | default_env.tres |
| Glow | off, measured: Golf Gone Far `docs/ios-perf.md` | default_env.tres |
| Fog | off | default_env.tres |
| Ambient | colour #BFC7D9, energy 0.6 | default_env.tres |
| Art test rig | sun 1.2 energy with shadows; camera fov 50 KEEP_WIDTH at (0, 3.2, 5.2) looking at (0, 0.5, 0) | scenes/test/art_test.tscn |

## Rendering from the command line
Headless Godot uses a dummy renderer and can't draw. Render a frame with Movie Maker (opens a window briefly, Metal):
`godot --path . --write-movie art/source/renders/smoke/art_test.png --quit-after 5 --fixed-fps 30 scenes/test/art_test.tscn`
