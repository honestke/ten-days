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
  classes.RaycastParams = {
    members: { FilterDescendantsInstances: { type: "Instance[]" }, FilterType: { type: "Enum.RaycastFilterType" }, RespectCanCollide: { type: "boolean" } },
  };
  // Methods the type package declares by hand in roblox.d.ts.
  const extra = {
    Instance: ["FindFirstChild", "FindFirstChildOfClass", "WaitForChild", "GetChildren", "GetDescendants", "SetAttribute", "GetAttribute", "GetAttributeChangedSignal", "Destroy", "IsA", "Clone", "ClearAllChildren"],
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
    [...["shared", "server", "client"].flatMap(list), "test/mock.lua", "test/play.lua", "test/common.lua", "test/survive.lua", "test/systems.lua", "test/building.lua", "test/run.mjs"].flatMap((f) => read(f).match(/\w+/g)),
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

async function runLua(script, globals, api) {
  const { LuaFactory } = require("wasmoon");
  const engine = await new LuaFactory().createEngine();
  const exec = (text, chunk) => {
    engine.global.set("TEXT", text);
    engine.global.set("CHUNK", "@" + chunk);
    const why = engine.doStringSync(`
      local fn, err = load(TEXT, CHUNK)
      if not fn then return err end
      local ok, why = xpcall(fn, debug.traceback)
      return not ok and tostring(why) or nil`);
    if (why) throw new Error(why);
  };
  // Solid boxes: centre, rotation, half size, collides. Lua hands these over.
  const solids = [];
  const native = (name, fn) => engine.global.set(name, (...args) => fn(args) ?? undefined);
  native("NATIVE_SOLID", (a) => void (a.length > 1 ? (solids[a[0]] = a.slice(1)) : delete solids[a[0]]));
  native("NATIVE_BODY", ([x, y, z, floor]) => {
    for (const id in solids) {
      const b = solids[id];
      if (!b[15]) continue;
      const o = [x - b[0], y - b[1], z - b[2]];
      const at = [0, 1, 2].map((i) => b[3 + i] * o[0] + b[6 + i] * o[1] + b[9 + i] * o[2]);
      const [ax, , az] = at.map(Math.abs);
      if (floor ? ax <= b[12] + 0.01 && az <= b[14] + 0.01 && at[1] > 0 && at[1] - b[13] < 6
        : ax < b[12] + 0.9 && Math.abs(at[1]) < b[13] + 1.5 && az < b[14] + 0.9) return +id;
    }
    return 0;
  });
  native("NATIVE_RAY", ([x, y, z, dx, dy, dz]) => {
    let best = null, nearest = 1;
    solids.forEach((b, id) => {
      if (!b[15] || !b[16]) return;
      const o = [x - b[0], y - b[1], z - b[2]];
      let enter = 0, leave = nearest;
      for (let i = 0; i < 3 && enter <= leave; i++) {
        const at = b[3 + i] * o[0] + b[6 + i] * o[1] + b[9 + i] * o[2];
        const d = b[3 + i] * dx + b[6 + i] * dy + b[9 + i] * dz;
        const h = b[12 + i];
        if (Math.abs(d) < 1e-9) { if (Math.abs(at) > h) leave = -1; continue; }
        const p = (-h - at) / d, q = (h - at) / d;
        enter = Math.max(enter, Math.min(p, q));
        leave = Math.min(leave, Math.max(p, q));
      }
      // Like Roblox, a ray that starts inside a part does not hit it.
      if (enter > 0 && enter <= leave) { best = id; nearest = enter; }
    });
    return best;
  });
  exec(`API=${lua(api)}`, "api");
  exec(read("test/mock.lua"), "test/mock.lua");
  const files = (dir) => `{${list(dir).map((f) => `[${JSON.stringify(f)}]=${JSON.stringify(read(f)).replace(/\\u([0-9a-f]{4})/g, "\\u{$1}")}`).join(",")}}`;
  exec(`
    SHARED=mount(game:GetService("ReplicatedStorage"),"Shared","Folder",${files("shared")})
    SERVER=mount(game:GetService("ServerScriptService"),"Server","Script",${files("server")},"src/server/init.server.lua")
    CLIENT=mount(game:GetService("Players"),"Client","LocalScript",${files("client")},"src/client/init.client.lua")
    CLIENT.Parent=game:GetService("StarterPlayer")
    ${globals}`, "setup");
  if (/survive|systems|building/.test(script)) exec(read("test/common.lua"), "test/common.lua");
  exec(read(script), script);
}

if (isMainThread) {
  const start = Date.now();
  const { parse } = require("luaparse");
  for (const f of ["shared", "server", "client", "character"].flatMap(list)) parse(read(f), { luaVersion: "5.1" });
  console.log("ok   syntax");
  const data = api();
  const jobs = [["rules", "test/rules.lua", ""]];
  for (let n = 1; n <= 4; n++)
    jobs.push([`playthrough, ${n} player${n > 1 ? "s" : ""}`, "test/play.lua", `PLAYERS=${n} SKIP=${n % 2 === 0} SEED=${n * 7}`]);
  jobs.push(["systems", "test/systems.lua", "SEED=5"], ["building", "test/building.lua", "SEED=6"]);
  for (const [route, n] of [["Escape", 1], ["Escape", 3], ["Rescue", 1], ["Rescue", 2]])
    jobs.push([`${route} route, ${n} player${n > 1 ? "s" : ""}`, "test/survive.lua", `PLAYERS=${n} ROUTE=${JSON.stringify(route)} SEED=${n * 11}`]);
  const only = process.argv[2];
  if (only) jobs.splice(0, jobs.length, ...jobs.filter((j) => j[0].includes(only)));
  // One worker per job, six at a time at most.
  let failed = 0;
  const next = async () => {
    for (let job; (job = jobs.shift()); )
      await new Promise((done) => {
        const w = new Worker(fileURLToPath(import.meta.url), { workerData: { job, data } });
        w.on("error", (e) => { failed++; console.log(`FAIL ${job[0]}\n${e.message}`); });
        w.on("exit", (c) => { if (!c) console.log(`ok   ${job[0]}`); done(); });
      });
  };
  await Promise.all(Array.from({ length: 6 }, next));
  console.log(`${failed ? failed + " failed" : "All passed"} in ${((Date.now() - start) / 1000).toFixed(1)}s`);
  process.exitCode = failed ? 1 : 0;
} else {
  await runLua(workerData.job[1], workerData.job[2], workerData.data);
  process.exit(0);
}
