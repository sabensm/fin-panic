#!/usr/bin/env node
// Minimal stdio MCP client used by tools/smoke_test.sh.
//   node tools/mcp_probe.mjs <server-name-in-.mcp.json> list
//   node tools/mcp_probe.mjs <server> call <tool> '<json args>' [<tool> '<json args>' ...]
//   An args key "_save": "path.png" writes the tool's first image result there. Pseudo-tool: sleep {"ms":N}.
// Prints JSON lines: {"tools":[...]} or {"tool":..., "isError":..., "text":...}.
import { spawn } from "node:child_process";
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const [server, mode, ...rest] = process.argv.slice(2);
const cfg = JSON.parse(readFileSync(join(root, ".mcp.json"), "utf8")).mcpServers[server];
if (!cfg) { console.error(`no server '${server}' in .mcp.json`); process.exit(2); }

const child = spawn(cfg.command, cfg.args || [], {
  cwd: root, env: { ...process.env, ...(cfg.env || {}) }, stdio: ["pipe", "pipe", "pipe"],
});
let buf = "", nextId = 1; const waiting = new Map();
child.stdout.on("data", (d) => {
  buf += d;
  let i;
  while ((i = buf.indexOf("\n")) >= 0) {
    const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
    if (!line) continue;
    try { const m = JSON.parse(line); if (m.id && waiting.has(m.id)) { waiting.get(m.id)(m); waiting.delete(m.id); } } catch {}
  }
});
child.stderr.on("data", () => {});
const rpc = (method, params, timeoutMs = 60000) => new Promise((res, rej) => {
  const id = nextId++;
  const t = setTimeout(() => rej(new Error(`timeout: ${method}`)), timeoutMs);
  waiting.set(id, (m) => { clearTimeout(t); res(m); });
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
});
const notify = (method, params) => child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method, params }) + "\n");

try {
  await rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "slip3-smoke", version: "1" } }, 180000);
  notify("notifications/initialized", {});
  if (mode === "list") {
    const r = await rpc("tools/list", {});
    console.log(JSON.stringify({ tools: (r.result?.tools || []).map((t) => t.name) }));
  } else if (mode === "call") {
    for (let i = 0; i < rest.length; i += 2) {
      const name = rest[i], args = JSON.parse(rest[i + 1] || "{}");
      const save = args._save; delete args._save; // write the first image result to this path
      if (name === "sleep") { await new Promise((r) => setTimeout(r, args.ms || 1000)); continue; }
      const r = await rpc("tools/call", { name, arguments: args }, 180000);
      const content = r.result?.content || [];
      const img = content.find((c) => c.type === "image");
      if (save && img) { mkdirSync(dirname(save), { recursive: true }); writeFileSync(save, Buffer.from(img.data, "base64")); }
      const text = content.map((c) => c.text ?? `[${c.type}]`).join("\n") || JSON.stringify(r.error || {});
      console.log(JSON.stringify({ tool: name, isError: !!(r.error || r.result?.isError), text: text.slice(0, 2000) }));
    }
  }
} catch (e) {
  console.log(JSON.stringify({ error: String(e) }));
  process.exitCode = 1;
} finally {
  child.kill();
}
