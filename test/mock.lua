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
local walk
local function sleepUntil(finish)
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
-- Creatures walk in tenth-of-a-second steps between everything else.
function advance(seconds)
	local finish = clock + seconds
	while clock < finish - 1e-6 do
		local step = math.min(0.1, finish - clock)
		sleepUntil(clock + step)
		walk(step)
	end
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
function Vector3.new(x, y, z) return setmetatable({ __kind = "Vector3", X = x or 0, Y = y or 0, Z = z or 0 }, V) end
local dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local cross = function(a, b)
	return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
V.__index = function(v, k)
	if k == "Dot" then return dot elseif k == "Cross" then return cross end
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then
		local n = math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2)
		assert(n > 0, "Unit of a zero vector")
		return Vector3.new(v.X / n, v.Y / n, v.Z / n)
	end
	error("Vector3 has no " .. k, 2)
end
V.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	return Vector3.new(a.X * b, a.Y * b, a.Z * b)
end
V.__div = function(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end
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
function CFrame.fromMatrix(p, x, y, z)
	for _, axis in ipairs({ x, y, z }) do assert(math.abs(axis.Magnitude - 1) < 1e-3, "axis is not a unit vector") end
	assert(math.abs(dot(x, y)) + math.abs(dot(y, z)) + math.abs(dot(x, z)) < 1e-3, "axes are not square")
	assert(dot(cross(x, y), z) > 0.99, "axes are inside out")
	return raw(p, { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z })
end
function CFrame.lookAt(at, to)
	local b = (at - to).Unit
	local n = math.sqrt(b.X ^ 2 + b.Z ^ 2)
	assert(n > 1e-6, "lookAt straight up or down")
	local r = Vector3.new(b.Z / n, 0, -b.X / n)
	local u = Vector3.new(b.Y * r.Z - b.Z * r.Y, b.Z * r.X - b.X * r.Z, b.X * r.Y - b.Y * r.X)
	return raw(at, { r.X, u.X, b.X, r.Y, u.Y, b.Y, r.Z, u.Z, b.Z })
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
	if k == "LookVector" then return Vector3.new(-c.m[3], -c.m[6], -c.m[9]) end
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

-- Solid parts live on the JavaScript side, where rays are quick to trace.
local solidOf, partOf, building = {}, {}, {}
local function shareSolid(self)
	local p, c = data[self].props, data[self].props.CFrame
	-- Scenery nobody can touch never needs to reach the JavaScript side.
	if not p.CanCollide then
		if data[self].shared then NATIVE_SOLID(solidOf[self]) end
		data[self].shared = false
		return
	end
	data[self].shared = true
	NATIVE_SOLID(solidOf[self], c.Position.X, c.Position.Y, c.Position.Z, c.m[1], c.m[2], c.m[3], c.m[4], c.m[5], c.m[6],
		c.m[7], c.m[8], c.m[9], p.Size.X / 2, p.Size.Y / 2, p.Size.Z / 2, p.CanCollide and 1 or 0, building[self] and 1 or 0)
end

local function setParent(self, parent)
	local d = data[self]
	if d.parent then
		local kids = data[d.parent].kids
		for i, k in ipairs(kids) do if k == self then table.remove(kids, i) break end end
	end
	d.parent = parent
	if parent and solidOf[self] and d.shared == nil then shareSolid(self) end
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
	if data[self].dead then return end
	if data[self].shared then NATIVE_SOLID(solidOf[self]) end
	for tag in pairs(data[self].tags or {}) do
		TAGS[tag].list[self] = nil
		TAGS[tag].removed:Fire(self)
	end
	for _, k in ipairs(M.GetChildren(self)) do M.Destroy(k) end
	setParent(self, nil)
	data[self].dead = true
end
function M:PivotTo(c) self.HumanoidRootPart.CFrame = c end
function M:GetPivot() return self.HumanoidRootPart.CFrame end
function M:IsA(class) return isA(data[self].class, class) end
function M:ClearAllChildren() for _, k in ipairs(M.GetChildren(self)) do M.Destroy(k) end end
function M:Clone()
	local copy = make(data[self].class)
	for k, v in pairs(data[self].props) do
		if not (type(v) == "table" and rawget(v, "Connect")) then data[copy].props[k] = v end
	end
	for k, v in pairs(data[self].attrs) do data[copy].attrs[k] = v end
	for _, k in ipairs(data[self].kids) do setParent(M.Clone(k), copy) end
	return copy
end
TAGS = {}
local function tagged(tag)
	TAGS[tag] = TAGS[tag] or { list = {}, added = signal(), removed = signal() }
	return TAGS[tag]
end
function M:AddTag(inst, tag)
	data[inst].tags = data[inst].tags or {}
	data[inst].tags[tag] = true
	tagged(tag).list[inst] = true
	tagged(tag).added:Fire(inst)
end
function M:GetTagged(tag)
	local out = {}
	for inst in pairs(tagged(tag).list) do out[#out + 1] = inst end
	return out
end
function M:GetInstanceAddedSignal(tag) return tagged(tag).added end
function M:GetInstanceRemovedSignal(tag) return tagged(tag).removed end
function M:AddItem(inst, seconds) task.delay(seconds, function() M.Destroy(inst) end) end
function M:CanSetNetworkOwnership()
	local top = self
	while data[top].parent do top = data[top].parent end
	return top == game
end
function M:SetNetworkOwner() end
function M:BindToClose(fn) CLOSE = fn end

-- Rays only hit the building, which is all the game ever asks about.
local filtered = {}
function M:Raycast(from, direction, params)
	local filter = params.FilterDescendantsInstances
	if not filtered[filter] then
		filtered[filter] = true
		for _, top in ipairs(filter) do
			for _, part in ipairs(M.GetDescendants(top)) do
				if solidOf[part] then
					building[part] = true
					shareSolid(part)
				end
			end
		end
	end
	local hit = NATIVE_RAY(from.X, from.Y, from.Z, direction.X, direction.Y, direction.Z)
	return hit and { Instance = partOf[hit] } or nil
end

-- The solid part that a body standing at this point would overlap, or stand on.
function solidAt(at, floor)
	return partOf[NATIVE_BODY(at.X, at.Y, at.Z, floor and 1 or 0)]
end

-- Walks every creature towards where it was told to go, stopping at walls.
local movers, STILL = {}, Vector3.new()
function M:MoveTo(target) movers[self] = target end
walk = function(dt)
	for humanoid, target in pairs(movers) do
		local model = data[humanoid].parent
		if not model or data[model].dead or not data[model].parent or humanoid.Health <= 0 then
			movers[humanoid] = nil
		else
			-- Plain numbers here: this runs more than anything else in the tests.
			local root = data[humanoid].rootPart or model.HumanoidRootPart
			data[humanoid].rootPart = root
			local p = data[root].props
			local at = p.CFrame.Position
			local x, z = target.X - at.X, target.Z - at.Z
			local left = math.sqrt(x * x + z * z)
			local v = STILL
			if left > 0.5 and not p.Anchored then
				x, z = x / left, z / left
				local step = math.min(left, humanoid.WalkSpeed * dt)
				local ax, az, sx, sz = x * (step + 1), z * (step + 1), -z * 0.9, x * 0.9
				if not NATIVE_RAY(at.X + sx, 2, at.Z + sz, ax, 0, az) and not NATIVE_RAY(at.X - sx, 2, at.Z - sz, ax, 0, az) then
					p.CFrame = raw(Vector3.new(at.X + x * step, at.Y, at.Z + z * step), { -z, 0, -x, 0, 1, 0, x, 0, -z })
					v = Vector3.new(x * humanoid.WalkSpeed, 0, z * humanoid.WalkSpeed)
				end
			end
			p.AssemblyLinearVelocity = v
		end
	end
end

-- Saves, kept for the whole run. STORE_DOWN makes every request fail.
STORE = {}
local function deep(v)
	if type(v) ~= "table" then
		assert(type(v) == "string" or type(v) == "number" or type(v) == "boolean", "cannot save a " .. type(v))
		return v
	end
	local out = {}
	for k, x in pairs(v) do out[k] = deep(x) end
	return out
end
function M:GetDataStore() return make("DataStore") end
function M:UpdateAsync(key, fn)
	task.wait(0.1)
	if STORE_DOWN then error("Saving is unavailable") end
	local new = fn(STORE[key] and deep(STORE[key]) or nil)
	if new ~= nil then STORE[key] = deep(new) end
end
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
for _, name in ipairs({ "Play", "SetCore", "PromptGamePassPurchase", "SetCoreGuiEnabled", "ReleaseFocus", "CaptureFocus" }) do M[name] = function() end end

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
	if solidOf[self] and d.shared ~= nil and (k == "CFrame" or k == "Size" or k == "CanCollide") then shareSolid(self) end
	if d.class == "Humanoid" and k == "Health" and v <= 0 and not d.died then
		d.died = true
		self.Died:Fire()
	end
end
make = function(class)
	assert(API.classes[class], "No such class " .. class)
	local self = setmetatable({}, Inst)
	rawset(self, "__kind", "Instance")
	data[self] = { class = class, props = { Name = class }, kids = {}, attrs = {}, changed = {} }
	if isA(class, "BasePart") then
		data[self].props.CanCollide = true
		data[self].props.CFrame = CFrame.new()
		data[self].props.Size = Vector3.new(4, 1, 2)
		data[self].props.AssemblyLinearVelocity = Vector3.new()
		partOf[#partOf + 1] = self
		solidOf[self] = #partOf
	end
	if class == "Humanoid" then
		data[self].props.Health, data[self].props.MaxHealth, data[self].props.WalkSpeed = 100, 100, 16
	end
	if class == "ProximityPrompt" then data[self].props.Enabled = true end
	return self
end
Instance = { new = function(class) return make(class) end }
RaycastParams = { new = function() return make("RaycastParams") end }

game = make("DataModel")
workspace = game:GetService("Workspace")
local terrain = make("Terrain")
terrain.CanCollide = false
setParent(terrain, workspace)
data[workspace].props.Terrain = terrain
for _, name in ipairs({ "FillBlock", "FillBall", "FillCylinder", "SetMaterialColor" }) do
	M[name] = function(_, ...) for i = 1, select("#", ...) do assert(select(i, ...) ~= nil, name .. " got nil") end end
end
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
