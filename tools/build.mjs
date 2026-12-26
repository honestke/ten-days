// Packs src/ into build/TenDays.rbxlx, a place file Roblox Studio opens directly.
// The folder layout matches default.project.json, so Rojo works as well.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
let next = 0;

const item = (cls, name, props = "", children = "") =>
  `<Item class="${cls}" referent="RBX${next++}"><Properties><string name="Name">${name}</string>${props}</Properties>${children}</Item>`;

function code(file) {
  const text = fs.readFileSync(file, "utf8").replaceAll("\r\n", "\n");
  return `<ProtectedString name="Source"><![CDATA[${text.replaceAll("]]>", "]]]]><![CDATA[>")}]]></ProtectedString>`;
}

function folder(dir, name) {
  const files = fs.readdirSync(dir).sort();
  const children = files
    .filter((f) => f.endsWith(".lua") && !f.startsWith("init."))
    .map((f) => item("ModuleScript", f.slice(0, -4), code(path.join(dir, f))))
    .join("");
  const init = files.find((f) => f.startsWith("init."));
  if (!init) return item("Folder", name, "", children);
  const cls = init.includes(".server.") ? "Script" : "LocalScript";
  return item(cls, name, code(path.join(dir, init)), children);
}

const src = (name) => path.join(root, "src", name);
const place = `<roblox version="4">${[
  item("Workspace", "Workspace", `<bool name="StreamingEnabled">false</bool>`),
  item("Players", "Players"),
  item("Lighting", "Lighting"),
  item("ReplicatedStorage", "ReplicatedStorage", "", folder(src("shared"), "Shared")),
  item("ServerScriptService", "ServerScriptService", "", folder(src("server"), "Server")),
  item(
    "StarterPlayer",
    "StarterPlayer",
    `<token name="CameraMode">1</token>`,
    item("StarterPlayerScripts", "StarterPlayerScripts", "", folder(src("client"), "Client")),
  ),
].join("")}</roblox>\n`;

fs.mkdirSync(path.join(root, "build"), { recursive: true });
const out = path.join(root, "build", "TenDays.rbxlx");
fs.writeFileSync(out, place);
console.log(`Built ${path.relative(root, out)} (${Math.round(place.length / 1024)} KB, ${next} objects)`);
