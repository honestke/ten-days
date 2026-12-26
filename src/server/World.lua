-- Builds the park, the circus, the van and the facility's central atrium.
local Lighting = game:GetService("Lighting")

local Build = require(script.Parent.Build)
local Scenery = require(script.Parent.Scenery)

local World = {}

local rgb = Color3.fromRGB
local box = Build.box

World.ParkSpawn = CFrame.new(0, 4, 70)
World.AtriumFrame = CFrame.new(0, 0, 2000)

local function folder(name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = workspace
	return f
end

local function buildPark()
	local park = folder("Park")
	local f = CFrame.new(0, 0, 0)
	-- The ground people see is terrain; this catches anyone who slips through.
	box(park, f, 0, -2.2, 0, 260, 2, 260, { Transparency = 1 })
	Scenery.grounds()
	Scenery.woods(park)
	for _, side in ipairs({ -1, 1 }) do
		box(park, f, side * 130, 0, 0, 1, 30, 260, { Transparency = 1 })
		box(park, f, 0, 0, side * 130, 260, 30, 1, { Transparency = 1 })
	end

	local spawnPad = box(park, f, 0, 0, 70, 12, 0.2, 8, {
		ClassName = "SpawnLocation",
		Transparency = 1,
	})
	spawnPad.Neutral = true
	spawnPad.Duration = 0

	local sign = box(park, f, 0, 14, 50, 40, 8, 1, { Color = rgb(140, 24, 32) })
	Build.text(sign, Enum.NormalId.Back, "WONDERLIGHT PARK", rgb(255, 226, 150), rgb(120, 16, 26))
	local brass = { Color = rgb(196, 152, 74), Material = Enum.Material.Metal, CanCollide = true }
	for _, x in ipairs({ -19, 19 }) do
		Build.tube(park, f, x, 0, 50, 23, 1.4, brass)
		Build.tube(park, f, x, 0, 50, 1.6, 3, { Color = rgb(90, 84, 80) })
		Build.blob(park, CFrame.new(x, 24, 50), Vector3.new(2.6, 2.6, 2.6), { Color = rgb(255, 206, 130), Material = Enum.Material.Neon })
	end
	for i = 0, 20 do
		for _, y in ipairs({ 13.7, 22.3 }) do
			Build.blob(park, CFrame.new(-20 + i * 2, y, 50.4), Vector3.new(0.7, 0.7, 0.7), {
				Color = rgb(255, 214, 140),
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
		end
	end

	Scenery.ferrisWheel(park, -70, 0)
	Scenery.carousel(park, 64, 8)

	-- Stalls and lamps along the path
	for i, z in ipairs({ 35, 10, -15 }) do
		for _, side in ipairs({ -1, 1 }) do
			local colour = (i + side) % 2 == 0 and rgb(180, 44, 48) or rgb(44, 104, 128)
			box(park, f, side * 22, 0, z, 10, 4, 6, { Color = rgb(120, 82, 52), Material = Enum.Material.WoodPlanks })
			Scenery.stall(park, side * 22, z, colour, i * 10 + side)
			Scenery.streetLamp(park, side * 9.5, z + 10)
		end
		Scenery.bulbs(park, Vector3.new(-9.5, 13.8, z + 10), Vector3.new(9.5, 13.8, z + 10), 10, 2)
		if i > 1 then
			for _, x in ipairs({ -9.5, 9.5 }) do
				Scenery.bulbs(park, Vector3.new(x, 13.8, z + 35), Vector3.new(x, 13.8, z + 10), 12, 2)
			end
		end
	end

	-- The circus tent from outside
	local tent = CFrame.new(0, 0, -85)
	for i = 1, 22 do
		local turn = tent * CFrame.Angles(0, (i + 0.5) * math.pi / 12, 0)
		local colour = i % 2 == 0 and rgb(168, 32, 40) or rgb(236, 226, 204)
		box(park, turn, 0, 0, 28, 7.5, 22, 0.6, { Color = colour, Material = Enum.Material.Fabric })
	end
	Scenery.bigTop(park, tent)
	local curtain = box(park, f, 0, 0, -58, 14, 22, 1, { Color = rgb(24, 6, 10), Material = Enum.Material.Fabric })
	Build.text(curtain, Enum.NormalId.Back, "ONE NIGHT ONLY", rgb(255, 214, 120), rgb(24, 6, 10))

	local host = Build.figure(park, "MaskedMan", CFrame.new(0, 0, -50) * CFrame.Angles(0, math.pi, 0), rgb(70, 10, 18), rgb(240, 238, 230))
	World.HostPrompt = Build.prompt(host.PrimaryPart, "Follow him inside", "The masked man", 0.5)
	World.HostPrompt.MaxActivationDistance = 13

	-- The difficulty board by the path.
	local board = box(park, f, 10, 1, 58, 0.6, 6, 9, { Color = rgb(60, 40, 30), Material = Enum.Material.WoodPlanks })
	World.DifficultyLabel = Build.text(board, Enum.NormalId.Left, "", rgb(255, 226, 150), rgb(40, 20, 24))
	World.DifficultyPrompt = Build.prompt(board, "Change", "Difficulty", 0.3)
end

local function buildCircus()
	local circus = folder("Circus")
	local f = CFrame.new(0, 0, 600)
	box(circus, f, 0, -1, 0, 60, 1, 60, { Color = rgb(94, 66, 40), Material = Enum.Material.Sand })
	box(circus, f, 0, 30, 0, 60, 1, 60, { Color = rgb(60, 10, 16), Material = Enum.Material.Fabric })
	for i = 0, 11 do
		local x = -27.5 + i * 5
		local colour = i % 2 == 0 and rgb(120, 16, 26) or rgb(200, 186, 160)
		box(circus, f, x, 0, -30, 5, 30, 1, { Color = colour, Material = Enum.Material.Fabric })
		box(circus, f, x, 0, 30, 5, 30, 1, { Color = colour, Material = Enum.Material.Fabric })
		box(circus, f, -30, 0, x, 1, 30, 5, { Color = colour, Material = Enum.Material.Fabric })
		box(circus, f, 30, 0, x, 1, 30, 5, { Color = colour, Material = Enum.Material.Fabric })
	end
	Scenery.canopy(circus, f, 42, 21, 29.4, 24, rgb(120, 16, 26))
	for i = 0, 7 do
		local turn = f * CFrame.Angles(0, (i + 0.5) * math.pi / 4, 0)
		Build.tube(circus, turn, 0, 0, 27, 24, 0.8, { Color = rgb(196, 152, 74), Material = Enum.Material.Metal })
		Scenery.bulbs(circus, (turn * CFrame.new(0, 19, 27)).Position, (f * CFrame.new(0, 25, 0)).Position, 10, 2.5)
	end
	for i = 0, 12 do
		Build.blob(circus, f * CFrame.new(-12 + i * 2, 2, -5.8), Vector3.new(0.7, 0.7, 0.7), {
			Color = rgb(255, 206, 130),
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
	-- The footlights reach the stage and the first row.
	for _, x in ipairs({ -8, 8 }) do
		Build.light(Build.decor(circus, f, x, 2.4, -5, 0.2, 0.2, 0.2, { Transparency = 1 }), rgb(255, 190, 120), 1.6, 26)
	end
	for i = 0, 11 do
		local x = (i < 6 and -23 or 8) + (i % 6) * 3
		Build.tube(circus, f, x, 2, -21.4, 19, 2.6, { Color = rgb(96, 12, 20), Material = Enum.Material.Fabric })
	end
	box(circus, f, 0, 0, -14, 26, 2, 16, { Color = rgb(70, 44, 28), Material = Enum.Material.WoodPlanks })
	Build.figure(circus, "MaskedMan", CFrame.new(0, 2, 588) * CFrame.Angles(0, math.pi, 0), rgb(70, 10, 18), rgb(240, 238, 230))
	local spot = box(circus, f, 0, 26, -8, 3, 1, 3, { Color = rgb(255, 236, 190), Material = Enum.Material.Neon })
	Build.light(spot, rgb(255, 226, 170), 3, 44)

	World.CircusSeats = {}
	World.CircusGas = {}
	for i = 1, 4 do
		local x = -9 + (i - 1) * 6
		box(circus, f, x, 0, 13, 3, 1.4, 3, { Color = rgb(90, 20, 26), Material = Enum.Material.Fabric })
		box(circus, f, x, 1.4, 14.4, 3, 3, 0.4, { Color = rgb(90, 20, 26), Material = Enum.Material.Fabric })
		World.CircusSeats[i] = f * CFrame.new(x, 4.6, 12.6)
		local vent = box(circus, f, x, 0, 8, 2, 0.2, 2, { Color = rgb(30, 30, 30), Material = Enum.Material.DiamondPlate })
		World.CircusGas[i] = Build.gas(vent, rgb(170, 200, 160), 25)
	end
end

local function buildVan()
	local van = folder("Van")
	local f = CFrame.new(0, 0, 900)
	local steel = { Color = rgb(58, 60, 64), Material = Enum.Material.Metal }
	box(van, f, 0, -1, 0, 12, 1, 22, steel)
	box(van, f, 0, 10, 0, 12, 1, 22, steel)
	box(van, f, -6, 0, 0, 1, 10, 22, steel)
	box(van, f, 6, 0, 0, 1, 10, 22, steel)
	box(van, f, 0, 0, -11, 12, 10, 1, steel)
	box(van, f, 0, 0, 11, 12, 10, 1, steel)
	local rib = { Color = rgb(84, 86, 90), Material = Enum.Material.Metal }
	for z = -9, 9, 3 do
		for _, side in ipairs({ -1, 1 }) do
			Build.decor(van, f, side * 5.4, 0, z, 0.3, 10, 0.5, rib)
		end
		Build.decor(van, f, 0, 9.7, z, 11, 0.3, 0.5, rib)
	end
	Build.decor(van, f, 0, 0, 0, 5, 0.05, 21, { Color = rgb(70, 72, 76), Material = Enum.Material.DiamondPlate })
	Build.lamp(van, f, 0, 9.4, 0, rgb(255, 150, 110), 2.5, 24)
	World.VanSeats = {}
	for i = 1, 4 do
		local side = i % 2 == 0 and 1 or -1
		local z = i <= 2 and -4 or 4
		box(van, f, side * 4.4, 0, z, 2, 1.6, 6, { Color = rgb(36, 36, 40) })
		World.VanSeats[i] = f * CFrame.new(side * 3.4, 4.6, z) * CFrame.Angles(0, side * math.pi / 2, 0)
	end
end

-- Doorway `index` leads to that numbered holding room.
function World.wingFrame(index)
	return World.AtriumFrame * CFrame.Angles(0, (index - 1) * math.pi / 2, 0)
end

local function buildAtrium()
	local atrium = folder("Atrium")
	local f = World.AtriumFrame
	local wall = { Color = rgb(112, 116, 114), Material = Enum.Material.Plaster }
	box(atrium, f, 0, -1, 0, 80, 1, 80, { Color = rgb(92, 96, 96), Material = Enum.Material.CeramicTiles })
	box(atrium, f, 0, 24, 0, 80, 1, 80, { Color = rgb(40, 42, 44) })
	World.Seals = {}
	World.WingDoors = {}
	for i = 1, 4 do
		local wing = World.wingFrame(i)
		-- Two gaps: the holding room corridor at x = 0 and the wing door at x = 26.
		box(atrium, wing, -23, 0, -40, 34, 24, 1, wall)
		box(atrium, wing, 13, 0, -40, 14, 24, 1, wall)
		box(atrium, wing, 36, 0, -40, 8, 24, 1, wall)
		box(atrium, wing, 0, 12, -40, 12, 12, 1, wall)
		box(atrium, wing, 26, 12, -40, 12, 12, 1, wall)
		for _, part in ipairs({ { -23, 34 }, { 13, 14 }, { 36, 8 } }) do
			Scenery.dado(atrium, wing, part[1], -40, part[2], 1, rgb(70, 96, 92))
		end
		Scenery.ceiling(atrium, wing, 33, 21.5, -39, 39, rgb(104, 108, 110))
		Build.tube(atrium, wing, 38.6, 0, -38.6, 24, 2.4, { Color = rgb(74, 78, 80) })
		for _, x in ipairs({ -6.4, 6.4, 19.6, 32.4 }) do
			Build.decor(atrium, wing, x, 0, -39.3, 0.8, 12.6, 0.6, { Color = rgb(168, 130, 40), Material = Enum.Material.Metal })
		end
		World.Seals[i] = box(atrium, wing, 0, 0, -40, 12, 12, 1.2, { Color = rgb(70, 54, 40), Material = Enum.Material.CorrodedMetal })
		local plate = box(atrium, wing, 0, 13, -39.2, 14, 3, 0.4, { Color = rgb(20, 20, 20) })
		Build.text(plate, Enum.NormalId.Back, "HOLDING ROOM " .. i, rgb(255, 196, 90))
		Build.lamp(atrium, wing, 0, 23.4, -22, rgb(200, 226, 220), 1.6, 44)

		-- The four wings, sealed until the players have met.
		local names = { "CAFETERIA", "LABORATORIES", "SECURITY", "DORMITORIES" }
		local sign = box(atrium, wing, 26, 13, -39.2, 14, 3, 0.4, { Color = rgb(20, 20, 20) })
		Build.text(sign, Enum.NormalId.Back, names[i], rgb(255, 196, 90))
		local shut = box(atrium, wing, 26, 0, -40, 12, 12, 0.6, { Color = rgb(80, 30, 28), Material = Enum.Material.DiamondPlate })
		Build.text(shut, Enum.NormalId.Back, "LOCKDOWN", rgb(255, 120, 100), rgb(50, 14, 14))
		World.WingDoors[i] = shut
	end
	local pillar = box(atrium, f, 0, 0, 0, 8, 24, 8, { Color = rgb(54, 58, 60) })
	for _, y in ipairs({ 0, 5, 18, 22.6 }) do
		Build.decor(atrium, f, 0, y, 0, 8.6, 0.8, 8.6, { Color = rgb(38, 40, 42), Material = Enum.Material.Metal })
	end
	for i, face in ipairs({ "Front", "Back", "Left", "Right" }) do
		Build.text(pillar, Enum.NormalId[face], i % 2 == 0 and "DO NOT LEAVE YOUR ROOM" or "HELP ARRIVES ON DAY 10\n\n- someone was here", rgb(180, 40, 36))
	end
	World.AlarmLight = Build.light(pillar, rgb(255, 40, 30), 0, 60)
end

function World.atriumSpawn(slot)
	return World.wingFrame(slot) * CFrame.new(0, 4, -24) * CFrame.Angles(0, math.pi, 0)
end

function World.inAtrium(position)
	local p = World.AtriumFrame:PointToObjectSpace(position)
	return math.abs(p.X) < 38 and math.abs(p.Z) < 38 and p.Y > -2 and p.Y < 26
end

local function buildArena()
	local arena = folder("Arena")
	local f = CFrame.new(0, 0, 3000)
	World.ArenaFrame = f
	box(arena, f, 0, -1, 0, 160, 1, 160, { Color = rgb(58, 60, 64), Material = Enum.Material.Asphalt })
	for _, side in ipairs({ -1, 1 }) do
		box(arena, f, side * 80, 0, 0, 2, 40, 160, { Color = rgb(70, 74, 78) })
		box(arena, f, 0, 0, side * 80, 160, 40, 2, { Color = rgb(70, 74, 78) })
		for _, z in ipairs({ -50, 0, 50 }) do
			box(arena, f, side * 74, 0, z, 2, 26, 2, { Color = rgb(50, 52, 56), Material = Enum.Material.Metal })
			local flood = box(arena, f, side * 73, 25, z, 4, 2, 4, { Color = rgb(255, 240, 210), Material = Enum.Material.Neon })
			Build.light(flood, rgb(255, 236, 200), 2.4, 60)
		end
	end
	-- Lights strung over the middle, where the fight happens.
	for _, z in ipairs({ -50, 0, 50 }) do
		Build.rod(arena, (f * CFrame.new(-73, 34, z)).Position, (f * CFrame.new(73, 34, z)).Position, 0.3, { Color = rgb(30, 30, 34) })
		for _, x in ipairs({ -24, 24 }) do
			Build.tube(arena, f, x, 32.6, z, 1.6, 4.5, { Color = rgb(40, 42, 46), Material = Enum.Material.Metal })
			local bulb = Build.tube(arena, f, x, 32.2, z, 0.4, 3.8, { Color = rgb(255, 240, 210), Material = Enum.Material.Neon, CastShadow = false })
			Build.light(bulb, rgb(255, 232, 196), 1.6, 58)
		end
	end
	-- Containers to break line of sight and to dodge behind.
	for i, spot in ipairs({ { -40, -30 }, { 40, -30 }, { -40, 30 }, { 40, 30 } }) do
		box(arena, f, spot[1], 0, spot[2], 10, 10, 24, {
			Color = i % 2 == 0 and rgb(120, 50, 40) or rgb(50, 80, 100),
			Material = Enum.Material.CorrodedMetal,
		})
		Scenery.container(arena, f * CFrame.new(spot[1], 0, spot[2]), 10, 10, 24, i % 2 == 0 and rgb(132, 58, 46) or rgb(58, 90, 110))
	end
	local gate = box(arena, f, 0, 0, -78, 24, 20, 2, { Color = rgb(120, 40, 34), Material = Enum.Material.DiamondPlate })
	Build.text(gate, Enum.NormalId.Back, "WAY OUT", rgb(255, 220, 140), rgb(60, 20, 18))
	World.ArenaGate = gate
end

function World.arenaSpawn(slot)
	return World.ArenaFrame * CFrame.new(slot * 6 - 15, 4, 60)
end

function World.setMood(mood)
	Scenery.light(mood)
	if mood == "Park" then
		Lighting.ClockTime = 17.1
		Lighting.Ambient = rgb(104, 90, 96)
		Lighting.OutdoorAmbient = rgb(120, 96, 104)
		Lighting.Brightness = 3
		Lighting.FogColor = rgb(110, 80, 90)
		Lighting.FogEnd = 420
	elseif mood == "Arena" then
		-- Floodlit night, so every attack can be seen coming.
		Lighting.ClockTime = 0
		Lighting.Ambient = rgb(112, 104, 108)
		Lighting.OutdoorAmbient = rgb(112, 104, 108)
		Lighting.Brightness = 2
		Lighting.FogColor = rgb(24, 20, 26)
		Lighting.FogEnd = 500
	else
		Lighting.ClockTime = 0
		Lighting.Ambient = rgb(34, 36, 42)
		Lighting.OutdoorAmbient = rgb(10, 10, 14)
		Lighting.Brightness = 0
		Lighting.FogColor = rgb(6, 8, 10)
		Lighting.FogEnd = 130
	end
end

function World.build()
	buildPark()
	buildCircus()
	buildVan()
	buildAtrium()
	buildArena()
	World.setMood("Park")
end

return World
