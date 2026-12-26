// Packs src/ into build/TenDays.rbxlx, a place file Roblox Studio opens directly.
// The folder layout matches default.project.json, so Rojo works as well.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
let next = 0;
// "npm run build -- SURVIVE" or "-- BOSS" makes a test copy that skips ahead.
const start = process.argv[2] ?? "PARK";
if (!["PARK", "SURVIVE", "BOSS"].includes(start)) throw new Error("Start at PARK, SURVIVE or BOSS");

const item = (cls, name, props = "", children = "") =>
  `<Item class="${cls}" referent="RBX${next++}"><Properties><string name="Name">${name}</string>${props}</Properties>${children}</Item>`;

function code(file) {
  const text = fs.readFileSync(file, "utf8").replaceAll("\r\n", "\n").replace('StudioStart = "PARK"', `StudioStart = "${start}"`);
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
  item(
    "Workspace",
    "Workspace",
    `<bool name="StreamingEnabled">false</bool>`,
    // Blades of grass can only be switched on in the file, not by a script.
    item("Terrain", "Terrain", `<bool name="Decoration">true</bool><float name="GrassLength">0.2</float>`),
  ),
  // Roblox's newer, detailed surface textures. Off unless the file asks.
  item("MaterialService", "MaterialService", `<bool name="Use2022MaterialsXml">true</bool>`),
  item("Players", "Players"),
  // "Future" lighting, so the flashlight casts real shadows.
  item("Lighting", "Lighting", `<token name="Technology">4</token><bool name="GlobalShadows">true</bool>`),
  // Chat sits half way down the left side, clear of the objective and health.
  item(
    "TextChatService",
    "TextChatService",
    `<token name="ChatVersion">1</token>`,
    item(
      "ChatWindowConfiguration",
      "ChatWindowConfiguration",
      `<token name="HorizontalAlignment">1</token><token name="VerticalAlignment">0</token><float name="HeightScale">0.7</float>`,
    ),
  ),
  item("ReplicatedStorage", "ReplicatedStorage", "", folder(src("shared"), "Shared")),
  item("ServerScriptService", "ServerScriptService", "", folder(src("server"), "Server")),
  item(
    "StarterPlayer",
    "StarterPlayer",
    `<token name="CameraMode">1</token>`,
    item("StarterPlayerScripts", "StarterPlayerScripts", "", folder(src("client"), "Client")) +
      item(
        "StarterCharacterScripts",
        "StarterCharacterScripts",
        "",
        item("Script", "Health", code(path.join(src("character"), "Health.server.lua"))),
      ),
  ),
].join("")}</roblox>\n`;

fs.mkdirSync(path.join(root, "build"), { recursive: true });
const out = path.join(root, "build", start === "PARK" ? "TenDays.rbxlx" : `TenDays-${start}.rbxlx`);
fs.writeFileSync(out, place);
console.log(`Built ${path.relative(root, out)} (${Math.round(place.length / 1024)} KB, ${next} objects)`);
