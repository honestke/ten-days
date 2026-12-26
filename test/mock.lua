-- A tiny stand-in for the Roblox engine: virtual time, instances, maths.
-- API (classes, members, enums) comes from Roblox's published type data.
local clock = 1000
local sleepers = {}
local errors = {}
ERRORS = errors

local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(errors, debug.traceback(co, tostring(err)))
	end
end
local function spawn(fn, ...)
	local co = type(fn) == "thread" and fn or coroutine.create(fn)
	resume(co, ...)
	return co
end
task = {
	spawn = spawn,
	wait = function(n)
		local from = clock
		table.insert(sleepers, { at = clock + math.max(n or 0, 1 / 60), co = coroutine.running() })
		coroutine.yield()
		return clock - from
	end,
	delay = function(n, fn, ...)
		local args = { ... }
		table.insert(sleepers, { at = clock + n, co = coroutine.create(function() fn(table.unpack(args)) end) })
	end,
}
os.clock = function() return clock end
function advance(seconds)
	local finish = clock + seconds
	while true do
		local best
		for i, s in ipairs(sleepers) do
			if s.at <= finish and (not best or s.at < sleepers[best].at) then best = i end
		end
		if not best then break end
		local s = table.remove(sleepers, best)
		clock = math.max(clock, s.at)
		resume(s.co)
	end
	clock = finish
end

math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
math.noise = function() return 0.1 end

function typeof(v)
	return type(v) == "table" and rawget(v, "__kind") or type(v)
end
local function value(kind, fields, meta)
	fields.__kind = kind
	return setmetatable(fields, meta)
end

Vector3 = {}
local V = {}
function Vector3.new(x, y, z) return value("Vector3", { X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	error("Vector3 has no " .. k, 2)
end
V.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end

CFrame = {}
local C, cf = {}, nil
local function raw(p, m) return value("CFrame", { Position = p, m = m }, C) end
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
function CFrame.new(x, y, z)
	if typeof(x) == "Vector3" then return raw(x, ID) end
	return raw(Vector3.new(x, y, z), ID)
end
local function mul(a, b)
	local o = {}
	for r = 0, 2 do for c = 1, 3 do
		o[r * 3 + c] = a[r * 3 + 1] * b[c] + a[r * 3 + 2] * b[3 + c] + a[r * 3 + 3] * b[6 + c]
	end end
	return o
end
function CFrame.Angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	return raw(Vector3.new(), mul(mul({ 1, 0, 0, 0, cx, -sx, 0, sx, cx }, { cy, 0, sy, 0, 1, 0, -sy, 0, cy }), { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }))
end
local function toWorld(c, v)
	local m, p = c.m, c.Position
	return Vector3.new(
		p.X + m[1] * v.X + m[2] * v.Y + m[3] * v.Z,
		p.Y + m[4] * v.X + m[5] * v.Y + m[6] * v.Z,
		p.Z + m[7] * v.X + m[8] * v.Y + m[9] * v.Z)
end
C.__mul = function(a, b)
	if typeof(b) == "Vector3" then return toWorld(a, b) end
	return raw(toWorld(a, b.Position), mul(a.m, b.m))
end
local methods = {
	PointToWorldSpace = toWorld,
	PointToObjectSpace = function(c, v)
		local d, m = v - c.Position, c.m
		return Vector3.new(
			m[1] * d.X + m[4] * d.Y + m[7] * d.Z,
			m[2] * d.X + m[5] * d.Y + m[8] * d.Z,
			m[3] * d.X + m[6] * d.Y + m[9] * d.Z)
	end,
}
C.__add = function(a, v) return raw(a.Position + v, a.m) end
C.__index = function(c, k)
	if k == "Rotation" then return raw(Vector3.new(), c.m) end
	return methods[k] or error("CFrame has no " .. k, 2)
end

local function simple(kind, names)
	local lib = {}
	for _, name in ipairs(names) do
		lib[name] = function(...)
			for i = 1, select("#", ...) do assert(select(i, ...) ~= nil, kind .. "." .. name .. " got nil") end
			return value(kind, { ... }, {})
		end
	end
	return lib
end
Color3 = simple("Color3", { "new", "fromRGB" })
UDim2 = simple("UDim2", { "new", "fromScale", "fromOffset" })
Vector2 = simple("Vector2", { "new" })
ColorSequence = simple("ColorSequence", { "new" })
NumberSequence = simple("NumberSequence", { "new" })
NumberRange = simple("NumberRange", { "new" })
TweenInfo = simple("TweenInfo", { "new" })

Enum = setmetatable({}, { __index = function(_, enum)
	local names = API.enums[enum] or error("No such enum " .. enum, 2)
	return setmetatable({}, { __index = function(_, name)
		if not names[name] then error("No such enum item " .. enum .. "." .. name, 2) end
		local key = enum .. "." .. name
		names[key] = names[key] or value("Enum." .. enum, { Name = name, Value = names[name] }, {})
		return names[key]
	end })
end })

local function signal()
	local s = { list = {} }
	function s:Connect(fn) table.insert(self.list, fn) end
	function s:Fire(...) for _, fn in ipairs(self.list) do spawn(fn, ...) end end
	return s
end

local found = {}
local findMember
-- Looks a member up through the class chain once, then remembers it.
local function member(class, name)
	local known = found[class]
	if not known then
		known = {}
		found[class] = known
	end
	if known[name] == nil then known[name] = findMember(class, name) or false end
	return known[name] or nil
end
findMember = function(class, name)
	while class do
		local info = API.classes[class] or error("No such class " .. class)
		if info.members[name] then return info.members[name] end
		class = info.extends
	end
end
local function isA(class, base)
	while class do
		if class == base then return true end
		class = API.classes[class].extends
	end
	return false
end

local Inst = {}
local data = {}
local SERVICES = {}
local make

local function setParent(self, parent)
	local d = data[self]
	if d.parent then
		local kids = data[d.parent].kids
		for i, k in ipairs(kids) do if k == self then table.remove(kids, i) break end end
	end
	d.parent = parent
	if parent then table.insert(data[parent].kids, self) end
end

local M = {}
function M:FindFirstChild(name)
	for _, k in ipairs(data[self].kids) do if k.Name == name then return k end end
end
function M:FindFirstChildOfClass(class)
	for _, k in ipairs(data[self].kids) do if data[k].class == class then return k end end
end
function M:WaitForChild(name) return M.FindFirstChild(self, name) or error("Would wait forever for " .. name, 2) end
function M:GetChildren() return { table.unpack(data[self].kids) } end
function M:GetDescendants()
	local out = {}
	local function walk(i) for _, k in ipairs(data[i].kids) do out[#out + 1] = k walk(k) end end
	walk(self)
	return out
end
function M:SetAttribute(k, v)
	local d = data[self]
	local old = d.attrs[k]
	d.attrs[k] = v
	if old ~= v and d.changed[k] then d.changed[k]:Fire() end
end
function M:GetAttribute(k) return data[self].attrs[k] end
function M:GetAttributeChangedSignal(k)
	local d = data[self]
	d.changed[k] = d.changed[k] or signal()
	return d.changed[k]
end
function M:Destroy()
	for _, k in ipairs(M.GetChildren(self)) do M.Destroy(k) end
	setParent(self, nil)
	data[self].dead = true
end
function M:PivotTo(c) self.HumanoidRootPart.CFrame = c end
function M:TakeDamage(n) self.Health = math.max(0, self.Health - n) end
function M:FireClient(player, ...)
	assert(typeof(player) == "Instance" and player.Parent, "FireClient needs a connected player")
	if player == LOCAL then self.OnClientEvent:Fire(...) end
	if ... then table.insert(FX, { player = player, fx = (...) }) end
end
function M:FireAllClients(...)
	self.OnClientEvent:Fire(...)
	table.insert(FX, { fx = (...) })
end
function M:FireServer(...) self.OnServerEvent:Fire(LOCAL, ...) end
function M:GetPlayers() return M.GetChildren(self) end
function M:Kick(why) data[self].attrs.Kicked = why setParent(self, nil) end
function M:GetServerTimeNow() return clock end
function M:IsStudio() return false end
function M:BindToRenderStep(_, _, fn) table.insert(RENDER, fn) end
function M:Create(object, info, goal)
	assert(typeof(info) == "TweenInfo")
	return { Play = function() for k, v in pairs(goal) do object[k] = v end end }
end
function M:GetService(name)
	if not SERVICES[name] then
		SERVICES[name] = make(name)
		SERVICES[name].Name = name
		setParent(SERVICES[name], self)
	end
	return SERVICES[name]
end
for _, name in ipairs({ "Play", "SetCoreGuiEnabled", "ReleaseFocus", "CaptureFocus" }) do M[name] = function() end end

local DEFAULTS = { number = 0, boolean = false, string = "" }
Inst.__index = function(self, k)
	local d = data[self]
	if k == "Parent" then return d.parent end
	if k == "ClassName" then return d.class end
	if d.props[k] ~= nil then return d.props[k] end
	if k == "Position" and d.props.CFrame then return d.props.CFrame.Position end
	local info = member(d.class, k)
	if info then
		if info.type == "signal" then
			d.props[k] = signal()
			return d.props[k]
		elseif info.type == "method" then
			return M[k] or error("Mock is missing " .. d.class .. ":" .. k, 2)
		end
		return DEFAULTS[info.type]
	end
	return M.FindFirstChild(self, k) or error(k .. " is not a member of " .. d.class .. " " .. tostring(d.props.Name), 2)
end
Inst.__newindex = function(self, k, v)
	local d = data[self]
	if k == "Parent" then
		assert(not d.dead, "Parent of a destroyed instance is locked")
		return setParent(self, v)
	end
	local info = member(d.class, k) or error(k .. " is not a member of " .. d.class, 2)
	if info.ro or info.type == "method" or info.type == "signal" then error(d.class .. "." .. k .. " is read only", 2) end
	local want = info.type
	local got = typeof(v)
	if (DEFAULTS[want] ~= nil or want:match("^Enum%.") or _G[want]) and got ~= want and v ~= nil then
		error(d.class .. "." .. k .. " wants " .. want .. ", got " .. got, 2)
	end
	d.props[k] = v
end
make = function(class)
	assert(API.classes[class], "No such class " .. class)
	local self = setmetatable({}, Inst)
	rawset(self, "__kind", "Instance")
	data[self] = { class = class, props = { Name = class }, kids = {}, attrs = {}, changed = {} }
	if isA(class, "BasePart") then
		data[self].props.CanCollide = true
		data[self].props.CFrame = CFrame.new()
	end
	if class == "ProximityPrompt" then data[self].props.Enabled = true end
	return self
end
Instance = { new = function(class) return make(class) end }

game = make("DataModel")
workspace = game:GetService("Workspace")
workspace.CurrentCamera = make("Camera")
workspace.CurrentCamera.CFrame = CFrame.new()
FX, RENDER = {}, {}

-- Loads the project's scripts into the tree.
local sources, loaded = setmetatable({}, { __mode = "k" }), {}
local function run(inst)
	local s = sources[inst]
	local env = setmetatable({ script = inst }, { __index = _G, __newindex = function(_, k) error("Global write: " .. k, 2) end })
	local fn, err = load(s.text, "@" .. s.file, "t", env)
	if not fn then error(err) end
	return fn()
end
function require(inst)
	assert(typeof(inst) == "Instance", "require needs a ModuleScript")
	if loaded[inst] == nil then loaded[inst] = run(inst) end
	return loaded[inst]
end
function mount(parent, name, class, files, main)
	local top = make(class)
	top.Name = name
	setParent(top, parent)
	for file, text in pairs(files) do
		local short = file:match("([^/]+)%.lua$")
		if file == main then
			sources[top] = { file = file, text = text }
		else
			local m = make("ModuleScript")
			m.Name = short
			setParent(m, top)
			sources[m] = { file = file, text = text }
		end
	end
	return top
end
runScript = function(inst) return spawn(function() run(inst) end) end

local nextId = 100
function join(name, id)
	local player = make("Player")
	nextId = nextId + 1
	data[player].props.Name = name
	data[player].props.UserId = id or nextId
	data[player].props.DisplayName = name
	make("PlayerGui").Parent = player
	setParent(player, game:GetService("Players"))
	game:GetService("Players").PlayerAdded:Fire(player)
	if player.Parent then respawn(player) end
	return player
end
function respawn(player)
	if player.Character then player.Character:Destroy() end
	local character = make("Model")
	character.Name = player.Name
	local root = make("Part")
	root.Name = "HumanoidRootPart"
	root.CanCollide = false
	setParent(root, character)
	local humanoid = make("Humanoid")
	humanoid.MaxHealth, humanoid.Health = 100, 100
	setParent(humanoid, character)
	setParent(character, workspace)
	data[player].props.Character = character
	player.CharacterAdded:Fire(character)
end
function leave(player)
	game:GetService("Players").PlayerRemoving:Fire(player)
	setParent(player, nil)
end
function setLocal(player)
	LOCAL = player
	data[game:GetService("Players")].props.LocalPlayer = player
end
function press(prompt, player)
	if prompt.Enabled then prompt.Triggered:Fire(player) end
end
