// Checks syntax, rules and full playthroughs without needing Roblox Studio.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
import { Worker, isMainThread, workerData } from "node:worker_threads";

const require = createRequire(import.meta.url);
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const read = (...p) => fs.readFileSync(path.join(root, ...p), "utf8").replaceAll("\r\n", "\n");
const list = (dir) => fs.readdirSync(path.join(root, "src", dir)).map((f) => `src/${dir}/${f}`);

function api() {
  const classes = {}, enums = {};
  const dir = "node_modules/@rbxts/types/include/generated/";
  for (const file of ["PluginSecurity.d.ts", "None.d.ts"]) {
    const text = read(dir + file).replace(/\/\*[\s\S]*?\*\//g, "");
    for (const m of text.matchAll(/^interface (\w+)(?:<[^{]*?>)?(?: extends (\w+))?[^{]*\{([\s\S]*?)^\}/gm)) {
      const c = (classes[m[1]] ??= { members: {} });
      if (m[2] && m[2] !== "RBXObject") c.extends = m[2];
      for (const l of m[3].matchAll(/^    (readonly )?(\w+)(\(|<|\??: )(.*)$/gm)) {
        const method = l[3] === "(" || l[3] === "<";
        const type = method ? "method" : l[4].startsWith("RBXScriptSignal") ? "signal" : l[4].replace(/;$/, "");
        c.members[l[2]] = { ro: !!l[1], type };
      }
    }
  }
  for (const [name, type] of [["ClassName", "string"], ["Name", "string"], ["Parent", "Instance"]])
    classes.Instance.members[name] ??= { ro: name === "ClassName", type };
  // Methods the type package declares by hand in roblox.d.ts.
  const extra = {
    Instance: ["FindFirstChild", "FindFirstChildOfClass", "WaitForChild", "GetChildren", "GetDescendants", "SetAttribute", "GetAttribute", "GetAttributeChangedSignal", "Destroy"],
    RemoteEvent: ["FireClient", "FireAllClients", "FireServer"],
    TweenService: ["Create"], Players: ["GetPlayers"], ServiceProvider: ["GetService"],
  };
  for (const [c, names] of Object.entries(extra))
    for (const n of names) classes[c].members[n] ??= { type: "method" };
  for (const n of ["OnServerEvent", "OnClientEvent"]) classes.RemoteEvent.members[n] = { type: "signal" };
  const e = read(dir + "enums.d.ts").replace(/\/\*[\s\S]*?\*\//g, "");
  for (const m of e.matchAll(/^    export namespace (\w+) \{([\s\S]*?)^    \}/gm)) {
    enums[m[1]] = {};
    for (const i of m[2].matchAll(/interface (\w+) extends[^{]*\{[\s\S]*?Value: (\d+)/g)) enums[m[1]][i[1]] = +i[2];
  }
  // Loading every Roblox class is slow, so keep the ones this project names.
  // Anything misspelt is still missing here, and so still fails.
  const words = new Set(
    [...["shared", "server", "client"].flatMap(list), "test/mock.lua", "test/play.lua", "test/run.mjs"].flatMap((f) => read(f).match(/\w+/g)),
  );
  const keep = {};
  for (const name of Object.keys(classes))
    if (words.has(name)) for (let c = name; c && !keep[c]; c = classes[c].extends) keep[c] = classes[c];
  return { classes: keep, enums: Object.fromEntries(Object.entries(enums).filter(([n]) => words.has(n))) };
}

const lua = (v) =>
  v && typeof v === "object"
    ? `{${Object.entries(v).map(([k, x]) => `[${JSON.stringify(k)}]=${lua(x)}`).join(",")}}`
    : v === undefined ? "nil" : JSON.stringify(v);

function runLua(name, script, globals, api) {
  const { lua: L, lauxlib, lualib, to_luastring, to_jsstring } = require("fengari");
  const S = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(S);
  const exec = (text, chunk) => {
    const src = to_luastring(text);
    L.lua_getglobal(S, to_luastring("debug"));
    L.lua_getfield(S, -1, to_luastring("traceback"));
    L.lua_remove(S, -2);
    const h = L.lua_gettop(S);
    if (lauxlib.luaL_loadbuffer(S, src, src.length, to_luastring("@" + chunk)) || L.lua_pcall(S, 0, 0, h))
      throw new Error(to_jsstring(L.lua_tostring(S, -1)));
    L.lua_settop(S, h - 1);
  };
  exec(`API=${lua(api)}`, "api");
  exec(read("test/mock.lua"), "test/mock.lua");
  const files = (dir) => `{${list(dir).map((f) => `[${JSON.stringify(f)}]=${JSON.stringify(read(f)).replace(/\\u([0-9a-f]{4})/g, "\\u{$1}")}`).join(",")}}`;
  exec(`
    SHARED=mount(game:GetService("ReplicatedStorage"),"Shared","Folder",${files("shared")})
    SERVER=mount(game:GetService("ServerScriptService"),"Server","Script",${files("server")},"src/server/init.server.lua")
    CLIENT=mount(game:GetService("Players"),"Client","LocalScript",${files("client")},"src/client/init.client.lua")
    CLIENT.Parent=game:GetService("StarterPlayer")
    ${globals}`, "setup");
  exec(read(script), script);
}

if (isMainThread) {
  const start = Date.now();
  const { parse } = require("luaparse");
  for (const f of ["shared", "server", "client"].flatMap(list)) parse(read(f), { luaVersion: "5.1" });
  console.log("ok   syntax");
  const data = api();
  const jobs = [["rules", "test/rules.lua", ""]];
  for (let n = 1; n <= 4; n++)
    jobs.push([`playthrough, ${n} player${n > 1 ? "s" : ""}`, "test/play.lua", `PLAYERS=${n} SKIP=${n % 2 === 0} SEED=${n * 7}`]);
  // One worker per job, four at a time at most.
  let failed = 0;
  const next = async () => {
    for (let job; (job = jobs.shift()); )
      await new Promise((done) => {
        const w = new Worker(fileURLToPath(import.meta.url), { workerData: { job, data } });
        w.on("error", (e) => { failed++; console.log(`FAIL ${job[0]}\n${e.message}`); });
        w.on("exit", (c) => { if (!c) console.log(`ok   ${job[0]}`); done(); });
      });
  };
  await Promise.all([next(), next(), next(), next()]);
  console.log(`${failed ? failed + " failed" : "All passed"} in ${((Date.now() - start) / 1000).toFixed(1)}s`);
  process.exitCode = failed ? 1 : 0;
} else {
  runLua(workerData.job[0], workerData.job[1], workerData.job[2], workerData.data);
}
