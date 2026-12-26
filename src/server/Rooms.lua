-- The four holding rooms. Each has a mind, a parkour and a strength challenge.
-- Room space: the player starts at z = 0 and leaves through the door at z = 120.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Build = require(script.Parent.Build)
local Net = require(script.Parent.Net)
local Scenery = require(script.Parent.Scenery)
local Session = require(script.Parent.Session)
local World = require(script.Parent.World)

local Rooms = {}

local rgb = Color3.fromRGB
local box = Build.box
local FACE_IN = CFrame.Angles(0, math.pi, 0)
local LENGTH = 120
local CORRIDOR = 20

local live = {}

local THEMES = {
	{ name = "WARD", wall = rgb(150, 160, 156), lamp = rgb(214, 240, 232), dado = rgb(70, 116, 110), material = Enum.Material.CeramicTiles },
	{ name = "PLANT", wall = rgb(112, 100, 84), lamp = rgb(255, 204, 140), dado = rgb(96, 78, 52), material = Enum.Material.Brick },
	{ name = "STORES", wall = rgb(96, 108, 124), lamp = rgb(190, 214, 255), dado = rgb(62, 78, 100), material = Enum.Material.Concrete },
	{ name = "ARCHIVE", wall = rgb(126, 108, 108), lamp = rgb(255, 180, 160), dado = rgb(92, 60, 58), material = Enum.Material.Plaster },
}

local COLOURS = {
	RED = rgb(200, 50, 50),
	BLUE = rgb(60, 100, 210),
	GREEN = rgb(60, 160, 80),
	YELLOW = rgb(220, 190, 60),
}

local function slide(part, cf, seconds)
	TweenService:Create(part, TweenInfo.new(seconds), { CFrame = cf }):Play()
end

local function openDoor(door)
	door.CanCollide = false
	slide(door, door.CFrame * CFrame.new(0, 9.5, 0), 1.2)
end

local function spawnAt(room, z)
	return room.frame * CFrame.new(0, 4, z) * FACE_IN
end

local OBJECTIVES = {
	Mind = {
		"Find the four coloured notes and enter the code",
		"Light all five breakers",
		"Search the lockers for three fuses",
		"Decode the word and enter it at the terminal",
	},
	Parkour = {
		"Cross the pit",
		"Cross the bridge before it gives way",
		"Climb over the pit and mind the steam",
		"Get through the duct between the steam bursts",
	},
	Strength = {
		"Push the crate clear of the door",
		"Tear the planks off the door",
		"Crank the shutter open before it slips",
		"Pull all three levers before they reset",
	},
}

local function refreshObjective(room)
	local rec = room.rec
	for _, key in ipairs({ "Mind", "Parkour", "Strength" }) do
		if not rec.done[key] then
			Session.objective(rec, OBJECTIVES[key][room.index])
			return
		end
	end
	Session.objective(rec, "Leave your room and look for others")
end

local function complete(room, key)
	local rec = room.rec
	if rec.done[key] then
		return
	end
	rec.done[key] = true
	if key == "Mind" then
		openDoor(room.gateA)
		rec.spawn = spawnAt(room, 39)
	elseif key == "Parkour" then
		openDoor(room.gateB)
		rec.spawn = spawnAt(room, 94)
	else
		openDoor(room.exit)
	end
	refreshObjective(room)
	if rec.player then
		Net.notice(rec.player, key .. " challenge complete", true)
	end
end

-- A prompt only the room's owner can use, checked again on the server.
local function ownerPrompt(room, part, action, object, hold, callback)
	local prompt = Build.prompt(part, action, object, hold)
	prompt.Triggered:Connect(function(player)
		local rec = room.rec
		if room.closed or rec.player ~= player then
			return
		end
		local root = Session.body(rec)
		if not root or (root.Position - part.Position).Magnitude > Config.PromptRange then
			return
		end
		if not Net.allow(player, "prompt", math.max(0.15, hold * 0.8)) then
			return
		end
		callback(rec, prompt)
	end)
	return prompt
end

-- Challenge A: critical thinking ------------------------------------------

local function askFor(room, part, title, hint, answer)
	room.answer = answer
	ownerPrompt(room, part, "Use", title, 0, function(rec)
		if not rec.done.Mind then
			Net.fx(rec.player, { kind = "Input", title = title, hint = hint })
		end
	end)
	room.answerPart = part
end

local MIND = {}

MIND[1] = function(room)
	local puzzle = Rules.makeCode(math.random)
	local f, parent = room.frame, room.folder
	local poster = box(parent, f, -9, 5, 35.2, 7, 6, 0.3, { Color = rgb(30, 30, 30) })
	Build.text(poster, Enum.NormalId.Front, "PATIENT INTAKE ORDER\n" .. table.concat(puzzle.order, "\n"))
	-- Beds and cabinets, each hiding a note on its far side.
	local spots = {
		{ -13, 8 }, { 13, 10 }, { -13, 22 }, { 13, 25 },
	}
	for i, colour in ipairs(Rules.shuffle(puzzle.order, math.random)) do
		local x, z = spots[i][1], spots[i][2]
		box(parent, f, x, 0, z, 5, 5, 2, { Color = rgb(190, 196, 194), Material = Enum.Material.Metal })
		local note = box(parent, f, x, 2, z + 1.1, 2, 2, 0.1, { Color = COLOURS[colour] })
		local text = colour .. "\n" .. string.format("%d", puzzle.digits[colour])
		Build.text(note, Enum.NormalId.Back, text, rgb(255, 255, 255), COLOURS[colour])
	end
	local pad = box(parent, f, 8, 3, 35.2, 2, 3, 0.4, { Color = rgb(60, 66, 70), Material = Enum.Material.Metal })
	Build.text(pad, Enum.NormalId.Front, "KEYPAD", rgb(120, 255, 160))
	askFor(room, pad, "Door keypad", "Four digits", puzzle.answer)
end

MIND[2] = function(room)
	local state = Rules.makeSwitches(math.random)
	local f, parent = room.frame, room.folder
	local notice = box(parent, f, -11, 6, 35.2, 9, 5, 0.3, { Color = rgb(30, 30, 30) })
	Build.text(notice, Enum.NormalId.Front, "BREAKERS ARE LINKED\nEach one also flips its neighbours.\nAll five must be lit.")
	local lamps = {}
	local function show()
		for i, lamp in ipairs(lamps) do
			lamp.Color = state[i] and rgb(120, 255, 140) or rgb(90, 24, 20)
		end
	end
	for i = 1, 5 do
		local x = -12 + (i - 1) * 6
		box(parent, f, x, 0, 20, 2.5, 4, 1.5, { Color = rgb(70, 74, 78), Material = Enum.Material.Metal })
		lamps[i] = box(parent, f, x, 4, 20, 1.6, 1.6, 1.6, { Material = Enum.Material.Neon })
		ownerPrompt(room, lamps[i], "Throw", "Breaker " .. i, 0.1, function(rec)
			if rec.done.Mind then
				return
			end
			Rules.pressSwitch(state, i)
			show()
			if Rules.allOn(state) then
				complete(room, "Mind")
			end
		end)
	end
	room.switches = state
	show()
end

MIND[3] = function(room)
	local f, parent = room.frame, room.folder
	local hidden = Rules.makeFuses(math.random, 8)
	local found = 0
	for i = 1, 8 do
		local side = i <= 4 and -1 or 1
		local z = 6 + ((i - 1) % 4) * 7
		local locker = box(parent, f, side * 16, 0, z, 3, 8, 4, { Color = rgb(74, 92, 112), Material = Enum.Material.Metal })
		ownerPrompt(room, locker, "Search", "Locker " .. i, 0.8, function(rec, prompt)
			prompt.Enabled = false
			if hidden[i] then
				found = found + 1
				Net.notice(rec.player, "Fuse found (" .. string.format("%d", found) .. "/3)", true)
			else
				Net.notice(rec.player, "Empty", false)
			end
		end)
	end
	local fuseBox = box(parent, f, 8, 3, 35.2, 3, 4, 0.5, { Color = rgb(150, 120, 40), Material = Enum.Material.Metal })
	Build.text(fuseBox, Enum.NormalId.Front, "FUSES\n3 REQUIRED", rgb(20, 20, 20), rgb(190, 150, 50))
	ownerPrompt(room, fuseBox, "Fit fuses", "Fuse box", 0.8, function(rec)
		if found >= 3 then
			complete(room, "Mind")
		else
			Net.notice(rec.player, "You need three fuses", false)
		end
	end)
end

MIND[4] = function(room)
	local puzzle = Rules.makeCipher(math.random)
	local f, parent = room.frame, room.folder
	for _, z in ipairs({ 8, 18 }) do
		for _, x in ipairs({ -11, 11 }) do
			box(parent, f, x, 0, z, 10, 9, 2, { Color = rgb(88, 60, 40), Material = Enum.Material.WoodPlanks })
		end
	end
	local memo = box(parent, f, -11, 3, 19.2, 5, 4, 0.2, { Color = rgb(220, 210, 180) })
	local steps = string.format("%d", puzzle.shift)
	Build.text(memo, Enum.NormalId.Back, "MEMO: for security, every letter is moved " .. steps .. " forward. Count back to read it.", rgb(30, 24, 20), rgb(220, 210, 180))
	local screen = box(parent, f, 8, 3, 35.2, 6, 4, 0.4, { Color = rgb(10, 30, 16) })
	Build.text(screen, Enum.NormalId.Front, "PASSWORD\n" .. puzzle.cipher, rgb(110, 255, 140), rgb(6, 22, 12))
	askFor(room, screen, "Terminal", "Decoded word", puzzle.answer)
end

-- Challenge B: parkour ----------------------------------------------------

local function buildCourse(room)
	local course = Rules.Courses[room.index]
	local f, parent = room.frame, room.folder
	room.tiles, room.jets = {}, {}
	for _, p in ipairs(course.platforms) do
		local x, top, z, w, d = p[1], p[2], p[3], p[4], p[5]
		local plate = box(parent, f, x, top - 1, z, w, 1, d, {
			Color = course.collapsing and rgb(130, 90, 56) or rgb(120, 124, 128),
			Material = course.collapsing and Enum.Material.WoodPlanks or Enum.Material.DiamondPlate,
		})
		if course.collapsing then
			table.insert(room.tiles, { part = plate, x = x, top = top, z = z, w = w, d = d })
		end
		if p.climb then
			box(parent, f, x, 0, z - d / 2 - 1, 2, top, 2, {
				ClassName = "TrussPart",
				Color = rgb(190, 160, 60),
				Material = Enum.Material.Metal,
			})
		end
		if course.duct then
			local tin = { Color = rgb(104, 110, 114), Material = Enum.Material.Metal }
			box(parent, f, -w / 2 - 0.5, -1, z, 1, 12, d, tin)
			box(parent, f, w / 2 + 0.5, -1, z, 1, 12, d, tin)
			box(parent, f, 0, 10, z, w, 1, d, tin)
		end
	end
	for _, j in ipairs(course.jets) do
		local width = course.duct and 12 or 8
		local vent = box(parent, f, j[1], j[2], j[3], width, 0.1, 2, { Color = rgb(160, 60, 30) })
		local steam = Build.gas(vent, rgb(235, 240, 240), 70)
		table.insert(room.jets, { x = j[1], y = j[2], z = j[3], half = width / 2, offset = j[4], steam = steam })
	end
end

local function stepCourse(room, now)
	for _, jet in ipairs(room.jets) do
		jet.on = Rules.jetActive(now, jet.offset)
		jet.steam.Enabled = jet.on
	end
	for _, tile in ipairs(room.tiles) do
		if tile.fallsAt and now >= tile.fallsAt then
			tile.fallsAt = nil
			tile.backAt = now + Config.TileReturn
			tile.part.CanCollide = false
			tile.part.Transparency = 0.85
		elseif tile.backAt and now >= tile.backAt then
			tile.backAt = nil
			tile.part.CanCollide = true
			tile.part.Transparency = 0
			tile.part.Color = rgb(130, 90, 56)
		end
	end

	local rec = room.rec
	local root = Session.body(rec)
	if not root then
		return
	end
	local p = room.frame:PointToObjectSpace(root.Position)
	if math.abs(p.X) > 20 or p.Z < 0 or p.Z > LENGTH then
		return
	end
	if p.Y < -8 then
		if Session.hurt(rec, Config.FallDamage) then
			room.band = 0
			Session.place(rec)
		end
		return
	end
	for _, tile in ipairs(room.tiles) do
		local onTile = math.abs(p.X - tile.x) < tile.w / 2 + 0.5 and math.abs(p.Z - tile.z) < tile.d / 2 + 0.5
		if onTile and p.Y - tile.top < 4 and not tile.fallsAt and not tile.backAt then
			tile.fallsAt = now + Config.TileDelay
			tile.part.Color = rgb(190, 70, 40)
		end
	end
	for _, jet in ipairs(room.jets) do
		local inJet = math.abs(p.X - jet.x) < jet.half and math.abs(p.Z - jet.z) < 1.6
		if jet.on and inJet and p.Y - jet.y > 0 and p.Y - jet.y < 8 then
			Session.hurt(rec, Config.SteamDamage)
		end
	end

	-- The crossing only counts if each third of the pit was visited in order.
	if rec.done.Mind and not rec.done.Parkour then
		if p.Z < Rules.PitStart then
			room.band = 0
			room.crossStart = now
		elseif p.Z < Rules.PitEnd then
			local band = math.floor((p.Z - Rules.PitStart) / 14) + 1
			if band == room.band + 1 then
				room.band = band
			end
		elseif room.band == 3 and now - (room.crossStart or now) >= Config.MinCourseTime then
			complete(room, "Parkour")
		end
	end
end

-- Challenge C: strength ---------------------------------------------------

local STRENGTH = {}

STRENGTH[1] = function(room)
	local crate = box(room.folder, room.frame, 0, 0, 115, 11, 10, 6, { Color = rgb(120, 84, 50), Material = Enum.Material.WoodPlanks })
	local pushes = 0
	ownerPrompt(room, crate, "Push", "Heavy crate", 0.7, function(rec, prompt)
		if pushes >= 8 then
			return
		end
		pushes = pushes + 1
		slide(crate, room.frame * CFrame.new(-pushes * 1.45, 5, 115), 0.4)
		prompt.ObjectText = "Heavy crate " .. string.format("%d", pushes) .. "/8"
		if pushes >= 8 then
			prompt.Enabled = false
			complete(room, "Strength")
		end
	end)
end

STRENGTH[2] = function(room)
	local left = 5
	for i = 1, 5 do
		local plank = box(room.folder, room.frame, 0, i * 1.8 - 1, 118.6, 13, 1.2, 0.6, { Color = rgb(110, 74, 44), Material = Enum.Material.Wood })
		local hits = 0
		local prompt = ownerPrompt(room, plank, "Wrench", "Plank " .. i, 0.45, function(_, prompt)
			hits = hits + 1
			plank.CFrame = plank.CFrame * CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 5 or -5))
			if hits == 3 then
				prompt.Enabled = false
				plank:Destroy()
				left = left - 1
				if left == 0 then
					complete(room, "Strength")
				end
			end
		end)
		-- Spread the prompts out so they do not stack on one another.
		prompt.UIOffset = Vector2.new(0, (3 - i) * 20)
	end
end

STRENGTH[3] = function(room)
	local wheel = box(room.folder, room.frame, 10, 3, 118.4, 4, 4, 0.8, { Color = rgb(160, 60, 40), Material = Enum.Material.CorrodedMetal })
	room.crank = 0
	local shut = room.exit.CFrame
	local prompt
	prompt = ownerPrompt(room, wheel, "Crank", "Shutter wheel", 0.2, function(rec)
		if rec.done.Strength then
			return
		end
		room.crank = room.crank + Config.CrankGain
		wheel.CFrame = wheel.CFrame * CFrame.Angles(0, 0, math.rad(30))
		if room.crank >= 100 then
			prompt.Enabled = false
			room.exit.CFrame = shut
			complete(room, "Strength")
		end
	end)
	room.stepStrength = function(dt)
		if room.rec.done.Strength then
			return
		end
		room.crank = math.max(0, room.crank - Config.CrankDecay * dt)
		room.exit.CFrame = shut * CFrame.new(0, room.crank * 0.04, 0)
		prompt.ObjectText = "Shutter " .. string.format("%d", math.floor(room.crank)) .. "%"
	end
end

STRENGTH[4] = function(room)
	local levers = {}
	for i, x in ipairs({ -12, 0, 12 }) do
		local z = i == 2 and 98 or 114
		box(room.folder, room.frame, x, 0, z, 2, 3, 2, { Color = rgb(60, 62, 66), Material = Enum.Material.Metal })
		local lamp = box(room.folder, room.frame, x, 3, z, 1.2, 1.6, 1.2, { Color = rgb(120, 30, 24), Material = Enum.Material.Neon })
		levers[i] = { lamp = lamp, upAt = 0 }
		ownerPrompt(room, lamp, "Haul down", "Lever " .. i, 1.2, function()
			levers[i].upAt = os.clock() + Config.LeverHoldTime
			lamp.Color = rgb(120, 255, 140)
			for _, lever in ipairs(levers) do
				if lever.upAt <= os.clock() then
					return
				end
			end
			complete(room, "Strength")
		end)
	end
	room.stepStrength = function()
		if room.rec.done.Strength then
			return
		end
		for _, lever in ipairs(levers) do
			if lever.upAt <= os.clock() then
				lever.lamp.Color = rgb(120, 30, 24)
			end
		end
	end
end

-- Shell -------------------------------------------------------------------

local function buildShell(room)
	local theme = THEMES[room.index]
	local f, parent = room.frame, room.folder
	local wall = { Color = theme.wall, Material = theme.material }
	local floor = { Color = rgb(98, 100, 100), Material = Enum.Material.CeramicTiles }
	box(parent, f, 0, -1, 21, 36, 1, 42, floor)
	box(parent, f, 0, -1, 102, 36, 1, 36, floor)
	box(parent, f, 0, 20, 60, 38, 1, 122, { Color = rgb(44, 46, 48) })
	for _, x in ipairs({ -18.5, 18.5 }) do
		box(parent, f, x, 0, 60, 1, 20, 120, wall)
		box(parent, f, x, -25, 63, 1, 25, 44, wall)
	end
	box(parent, f, 0, 0, -0.5, 38, 20, 1, wall)
	box(parent, f, 0, -25, 41.5, 36, 24, 1, wall)
	box(parent, f, 0, -25, 84.5, 36, 24, 1, wall)
	box(parent, f, 0, -26, 63, 38, 1, 44, { Color = rgb(26, 40, 22), Material = Enum.Material.Slate })
	Scenery.sludge(parent, f, 0, -24.9, 63, 36, 42)
	for _, x in ipairs({ -18.5, 18.5 }) do
		Scenery.dado(parent, f, x, 21, 1, 42, theme.dado)
		Scenery.dado(parent, f, x, 102, 1, 36, theme.dado)
	end
	local frame = { Color = rgb(168, 130, 40), Material = Enum.Material.Metal }
	for _, z in ipairs({ 36, 90, LENGTH }) do
		for _, x in ipairs({ -11.5, 11.5 }) do
			Scenery.dado(parent, f, x, z, 13, 1, theme.dado)
		end
		for _, x in ipairs({ -5.3, 5.3 }) do
			Build.decor(parent, f, x, 0, z, 0.6, 10.5, 1.5, frame)
		end
		Build.decor(parent, f, 0, 10, z, 11.2, 0.6, 1.5, frame)
	end
	Scenery.ceiling(parent, f, -16.8, 18.2, 1, LENGTH - 1, rgb(104, 108, 110))
	-- Yellow edges, so the drop is easy to see.
	for _, z in ipairs({ 41.7, 84.3 }) do
		Build.decor(parent, f, 0, -0.1, z, 36, 0.14, 0.6, frame)
	end
	for _, z in ipairs({ 36, 90, LENGTH }) do
		Build.doorway(parent, f, z, 36, 20, 10, 10, wall)
	end
	local steel = { Color = rgb(90, 40, 36), Material = Enum.Material.DiamondPlate }
	room.gateA = box(parent, f, 0, 0, 36, 10, 10, 0.8, steel)
	room.gateB = box(parent, f, 0, 0, 90, 10, 10, 0.8, steel)
	room.exit = box(parent, f, 0, 0, LENGTH, 10, 10, 0.8, steel)

	local middle = LENGTH + CORRIDOR / 2
	box(parent, f, 0, -1, middle, 12, 1, CORRIDOR, floor)
	box(parent, f, 0, 12, middle, 14, 1, CORRIDOR, wall)
	box(parent, f, -6.5, 0, middle, 1, 12, CORRIDOR, wall)
	box(parent, f, 6.5, 0, middle, 1, 12, CORRIDOR, wall)

	for _, z in ipairs({ 14, 30, 63, 104 }) do
		Build.lamp(parent, f, 0, 19.4, z, theme.lamp, 0.9, 30)
	end
	Build.lamp(parent, f, 0, 11.4, middle, rgb(255, 80, 60), 0.7, 18)
	local title = box(parent, f, 0, 12, 35.2, 12, 3, 0.3, { Color = rgb(20, 20, 20) })
	Build.text(title, Enum.NormalId.Front, theme.name .. " / SUBJECT " .. room.index, rgb(255, 196, 90))
end

local function close(room)
	room.closed = true
	room.folder:Destroy()
	room.rec.room = nil
	live[room.index] = nil
end

-- Gives a player a room, building it fresh. Unfinished work starts again.
function Rooms.assign(rec)
	if rec.room and live[rec.room] and live[rec.room].rec == rec then
		refreshObjective(live[rec.room])
		return
	end
	local free = {}
	for i = 1, Config.MaxPlayers do
		if not live[i] then
			table.insert(free, i)
		end
	end
	local index = #free > 0 and free[math.random(#free)] or nil
	if not index then
		for i = 1, Config.MaxPlayers do
			if not live[i].rec.player then
				close(live[i])
				index = i
				break
			end
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "Room" .. index
	local room = {
		index = index,
		rec = rec,
		folder = folder,
		frame = World.wingFrame(index) * CFrame.new(0, 0, -(40 + CORRIDOR + LENGTH)),
		band = 0,
	}
	live[index] = room
	rec.room = index
	rec.done = { Mind = false, Parkour = false, Strength = false }
	buildShell(room)
	MIND[index](room)
	buildCourse(room)
	STRENGTH[index](room)
	folder.Parent = workspace

	local seal = World.Seals[index]
	seal.CanCollide = false
	seal.Transparency = 1

	refreshObjective(room)
	Session.move(rec, spawnAt(room, 5), false)
end

-- Closes every room, ready for a new game.
function Rooms.reset()
	for i = 1, Config.MaxPlayers do
		if live[i] then
			close(live[i])
		end
		World.Seals[i].CanCollide = true
		World.Seals[i].Transparency = 0
	end
end

function Rooms.get(index)
	return live[index]
end

function Rooms.step(now, dt)
	for _, room in pairs(live) do
		stepCourse(room, now)
		if room.stepStrength then
			room.stepStrength(dt)
		end
	end
end

function Rooms.start()
	Net.Submit.OnServerEvent:Connect(function(player, answer)
		if type(answer) ~= "string" or #answer > Config.MaxAnswerLength then
			return
		end
		local rec = Session.get(player)
		local room = rec and rec.room and live[rec.room]
		if not room or room.rec ~= rec or not room.answer or rec.done.Mind then
			return
		end
		if not Net.allow(player, "submit", 1) then
			return
		end
		local root = Session.body(rec)
		if not root or (root.Position - room.answerPart.Position).Magnitude > Config.PromptRange then
			return
		end
		if Rules.normalise(answer) == room.answer then
			complete(room, "Mind")
		else
			Net.notice(player, "ACCESS DENIED", false)
		end
	end)
end

return Rooms
