-- Plays the whole stage. PLAYERS sets the group size.
math.randomseed(SEED)
local Players = game:GetService("Players")
local Config = require(SHARED.Config)
local Rules = require(SHARED.Rules)
local state
-- The countdown logic is under test here, not its length.
Config.DayLength = 60

local function check(ok, why)
	if not ok then error(why, 2) end
end
-- Solid parts, listed once and re-listed whenever time moves on.
local solids
local engineAdvance = advance
local function advance(seconds)
	solids = nil
	engineAdvance(seconds)
end
local function until_(what, limit, test)
	for _ = 1, limit * 5 do
		if test() then return end
		advance(0.2)
	end
	error("Timed out: " .. what, 2)
end
local function phase() return state:GetAttribute("Phase") end
local function root(p) return p.Character.HumanoidRootPart end
local function health(p) return p.Character.Humanoid.Health end
local function heal(p) p.Character.Humanoid.Health = 100 end

local CLASSES = { Part = true, TrussPart = true, SpawnLocation = true }
local function nearby(pos, test)
	if not solids then
		solids = {}
		for _, part in ipairs(workspace:GetDescendants()) do
			if CLASSES[part.ClassName] and part.CanCollide then
				table.insert(solids, { part = part, cf = part.CFrame, size = part.Size, at = part.CFrame.Position, reach = part.Size.Magnitude / 2 + 8 })
			end
		end
	end
	for _, s in ipairs(solids) do
		if math.abs(s.at.X - pos.X) < s.reach and math.abs(s.at.Z - pos.Z) < s.reach then
			if test(s.cf:PointToObjectSpace(pos), s.size, s.part) then return s.part end
		end
	end
end
-- Is a body-sized space at this point clear of solid parts?
local function blocker(pos)
	return nearby(pos, function(o, s)
		return math.abs(o.X) < s.X / 2 + 0.9 and math.abs(o.Y) < s.Y / 2 + 1.5 and math.abs(o.Z) < s.Z / 2 + 0.9
	end)
end
local function floorUnder(pos)
	return nearby(pos, function(o, s)
		return math.abs(o.X) <= s.X / 2 + 0.01 and math.abs(o.Z) <= s.Z / 2 + 0.01 and o.Y > 0 and o.Y - s.Y / 2 < 6
	end) ~= nil
end

-- Server first, then player one's client in the same world.
runScript(SERVER)
check(#ERRORS == 0, ERRORS[1])
state = game:GetService("ReplicatedStorage").GameState
local Rooms = require(SERVER.Rooms)
local World = require(SERVER.World)
local remotes = game:GetService("ReplicatedStorage").Remotes
local group = {}
for i = 1, PLAYERS do
	group[i] = join("P" .. i, i)
	if i == 1 then
		setLocal(group[1])
		runScript(CLIENT)
	end
end
advance(1)
check(#ERRORS == 0, ERRORS[1])
for _, f in ipairs(RENDER) do f() end
check(phase() == "PARK", "should start in the park")
for _, p in ipairs(group) do check(floorUnder(root(p).Position), "no ground at park spawn") end
if PLAYERS == 4 then
	local fifth = join("Fifth", 5)
	check(fifth:GetAttribute("Kicked"), "a fifth player got in")
end

-- Park
press(World.HostPrompt, group[1])
advance(1)
check(phase() == "PARK" and group[1]:GetAttribute("Objective"):match("Find"), "followed him from far away")
for _, p in ipairs(group) do
	root(p).CFrame = CFrame.new(0, 3, -44)
	press(World.HostPrompt, p)
end
until_("circus", 10, function() return phase() == "CIRCUS" end)
advance(2)
for _, p in ipairs(group) do
	check(root(p).Anchored, "should be held in the seat")
	check(not blocker(root(p).Position + Vector3.new(0, 1, 0)), "seat is inside something")
end
if SKIP then
	for _, p in ipairs(group) do remotes.Skip.OnServerEvent:Fire(p) end
	until_("skip", 15, function() return phase() == "ROOMS" end)
else
	until_("van", 60, function() return phase() == "VAN" end)
	until_("rooms", 60, function() return phase() == "ROOMS" end)
end
advance(3)
check(#ERRORS == 0, ERRORS[1])

local function promptsNamed(folder, action)
	local out = {}
	for _, d in ipairs(folder:GetDescendants()) do
		if d.ClassName == "ProximityPrompt" and d.ActionText == action then out[#out + 1] = d end
	end
	return out
end

local function playRoom(p)
	local index = p:GetAttribute("Room")
	local room = Rooms.get(index)
	local f, folder = room.frame, room.folder
	local other = group[1] == p and group[2] or group[1]
	local function at(x, y, z) root(p).CFrame = f * CFrame.new(x, y, z) end
	local function near(part)
		-- Stand where a player would: two studs in front.
		local o = f:PointToObjectSpace(part.Position)
		at(o.X * 0.8, 3, o.Z - 4)
	end
	local function walk(fromZ, toZ, x)
		for z = fromZ, toZ, 1 do
			local hit = blocker(f:PointToWorldSpace(Vector3.new(x, 3, z)))
			check(not hit, "Room " .. index .. " path blocked at z " .. z)
			check(floorUnder(f:PointToWorldSpace(Vector3.new(x, 3, z))), "Room " .. index .. " no floor at z " .. z)
		end
	end
	local function use(prompt, wait)
		near(prompt.Parent)
		press(prompt, p)
		advance(wait or math.max(0.2, prompt.HoldDuration))
	end

	check(floorUnder(root(p).Position), "no floor at room spawn")
	if p == LOCAL then
		-- The camera must face down the room, not at the back wall.
		local ahead = workspace.CurrentCamera.CFrame.Rotation * Vector3.new(0, 0, -1)
		local want = f.Rotation * Vector3.new(0, 0, 1)
		check((ahead - want).Magnitude < 0.01, "camera faces the wrong way")
	end
	check(blocker(f:PointToWorldSpace(Vector3.new(0, 3, 36))), "first gate should be shut")

	-- Mind
	if index == 1 or index == 4 then
		local prompt = promptsNamed(folder, "Use")[1]
		local submit = remotes.Submit.OnServerEvent
		submit:Fire(p, room.answer)
		check(not p:GetAttribute("Mind"), "answered from across the room")
		use(prompt)
		for _, junk in ipairs({ 5, {}, string.rep("A", 5000), "WRONG" }) do submit:Fire(p, junk) end
		submit:Fire(p, room.answer)
		check(not p:GetAttribute("Mind"), "answers are not rate limited")
		advance(1.1)
		if other and other ~= p then submit:Fire(other, room.answer) end
		check(not p:GetAttribute("Mind"), "another player answered")
		submit:Fire(p, " " .. room.answer:lower() .. " ")
	elseif index == 2 then
		local prompts = promptsNamed(folder, "Throw")
		table.sort(prompts, function(a, b) return a.ObjectText < b.ObjectText end)
		local before = table.concat({ tostring(room.switches[1]), tostring(room.switches[2]) })
		near(prompts[1].Parent)
		if other ~= p then prompts[1].Triggered:Fire(other) end
		check(before == tostring(room.switches[1]) .. tostring(room.switches[2]), "another player used a breaker")
		for mask = 1, 31 do
			local try = { table.unpack(room.switches) }
			for i = 1, 5 do if (mask >> (i - 1)) & 1 == 1 then Rules.pressSwitch(try, i) end end
			if Rules.allOn(try) then
				for i = 1, 5 do if (mask >> (i - 1)) & 1 == 1 then use(prompts[i]) end end
				break
			end
		end
	else
		local fit = promptsNamed(folder, "Fit fuses")[1]
		use(fit)
		check(not p:GetAttribute("Mind"), "fuse box worked with no fuses")
		for _, prompt in ipairs(promptsNamed(folder, "Search")) do use(prompt) end
		use(fit)
	end
	check(p:GetAttribute("Mind") == true, "Room " .. index .. " mind challenge did not finish")
	advance(1.5)
	walk(3, 41, 3.5)

	-- Parkour: a teleport must not count, a fall must hurt and send you back
	at(0, 3, 39)
	advance(0.3)
	at(0, 3, 87)
	advance(4)
	check(not p:GetAttribute("Parkour"), "teleporting over the pit counted")
	heal(p)
	at(0, -20, 63)
	advance(0.3)
	check(health(p) < 100, "falling did no damage")
	check(math.abs(f:PointToObjectSpace(root(p).Position).Z - 39) < 0.1, "not returned to the ledge")
	heal(p)
	at(0, 3, 40)
	advance(0.3)
	local stops = { { 0, 0, 40 } }
	for _, s in ipairs(Rules.Courses[index].platforms) do stops[#stops + 1] = s end
	stops[#stops + 1] = { 0, 0, 87 }
	for i = 2, #stops do
		local a, b = stops[i - 1], stops[i]
		check(floorUnder(f:PointToWorldSpace(Vector3.new(b[1], b[2] + 3, b[3]))), "platform missing")
		check(not blocker(f:PointToWorldSpace(Vector3.new(b[1], b[2] + 3, b[3]))), "platform obstructed")
		for s = 1, 4 do
			local t = s / 4
			at(a[1] + (b[1] - a[1]) * t, math.max(a[2], b[2]) + 4, a[3] + (b[3] - a[3]) * t)
			advance(0.16)
			check(p.Character.Humanoid.Health > 0, "died on a normal crossing")
		end
	end
	advance(2)
	check(p:GetAttribute("Parkour") == true, "Room " .. index .. " parkour did not finish")
	heal(p)
	walk(85, 94, 3.5)

	-- Dying puts you back at the latest checkpoint
	p.Character.Humanoid.Health = 0
	respawn(p)
	advance(0.5)
	check(math.abs(f:PointToObjectSpace(root(p).Position).Z - 94) < 0.1, "respawn lost the checkpoint")

	-- Strength
	if index == 1 then
		local prompt = promptsNamed(folder, "Push")[1]
		for _ = 1, 8 do use(prompt) end
	elseif index == 2 then
		for _, prompt in ipairs(promptsNamed(folder, "Wrench")) do
			for _ = 1, 3 do use(prompt) end
		end
	elseif index == 3 then
		local prompt = promptsNamed(folder, "Crank")[1]
		use(prompt)
		advance(3)
		check(room.crank == 0, "shutter should slip back")
		for _ = 1, 30 do use(prompt, 0.35) end
	else
		local prompts = promptsNamed(folder, "Haul down")
		use(prompts[1])
		use(prompts[2])
		advance(15)
		use(prompts[3])
		check(not p:GetAttribute("Strength"), "levers should reset")
		-- Allow a two-second run between levers.
		for i = 1, 3 do use(prompts[i], 3.2) end
	end
	check(p:GetAttribute("Strength") == true, "Room " .. index .. " strength did not finish")
	advance(1.5)
	walk(94, 150, 3.5)
	at(0, 3, 155)
	advance(0.5)
	check(p:GetAttribute("Reunited") == true, "not counted as reunited")
end

for i = 1, PLAYERS do
	-- A drop-out half way through keeps their place.
	if i == 2 then
		local id, room = group[2].UserId, group[2]:GetAttribute("Room")
		leave(group[2])
		advance(3)
		group[2] = join("P2", id)
		advance(1)
		check(group[2]:GetAttribute("Room") == room, "rejoining lost the room")
	end
	check(phase() == "ROOMS", "moved on before everyone was out")
	if PLAYERS == 3 and i == 3 then
		-- This one quits for good: the others wait, then carry on.
		leave(group[3])
		group[3] = nil
		advance(Config.RejoinTime - 5)
		check(phase() == "ROOMS", "did not wait for the missing player")
		advance(5)
		break
	end
	playRoom(group[i])
	check(#ERRORS == 0, ERRORS[1])
end

until_("reunion", 5, function() return phase() == "REUNION" end)
until_("countdown", 30, function() return phase() == "SURVIVE" end)
for _, p in ipairs(group) do
	local spawn = World.atriumSpawn(1).Position
	check(floorUnder(spawn) and not blocker(spawn), "atrium spawn is bad")
end
check(state:GetAttribute("Day") == 1, "day one")
advance(Config.DayLength + 1)
check(state:GetAttribute("Day") == 2, "day two")
leave(group[#group])
advance(1)
if PLAYERS > 1 then
	local late = join("Late", 50)
	advance(1)
	check(World.inAtrium(root(late).Position), "late joiner should reach the atrium")
end
until_("day ten", Config.DayLength * 9, function() return phase() == "END" end)
advance(10)
check(#ERRORS == 0, ERRORS[1])
