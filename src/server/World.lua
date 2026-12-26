-- Builds the park, the circus, the van and the facility's central atrium.
local Lighting = game:GetService("Lighting")

local Build = require(script.Parent.Build)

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
	box(park, f, 0, -2, 0, 260, 2, 260, { Color = rgb(52, 84, 48), Material = Enum.Material.Grass })
	box(park, f, 0, 0, 10, 14, 0.1, 150, { Color = rgb(120, 110, 100), Material = Enum.Material.Pavement })
	for _, side in ipairs({ -1, 1 }) do
		box(park, f, side * 130, 0, 0, 1, 30, 260, { Transparency = 1 })
		box(park, f, 0, 0, side * 130, 260, 30, 1, { Transparency = 1 })
	end

	local spawnPad = box(park, f, 0, 0, 70, 12, 0.2, 8, {
		ClassName = "SpawnLocation",
		Color = rgb(120, 110, 100),
	})
	spawnPad.Neutral = true
	spawnPad.Duration = 0

	local sign = box(park, f, 0, 14, 50, 40, 8, 1, { Color = rgb(140, 24, 32) })
	Build.text(sign, Enum.NormalId.Back, "WONDERLIGHT PARK", rgb(255, 226, 150), rgb(120, 16, 26))
	box(park, f, -19, 0, 50, 1.5, 14, 1.5, { Color = rgb(230, 230, 230) })
	box(park, f, 19, 0, 50, 1.5, 14, 1.5, { Color = rgb(230, 230, 230) })

	-- Ferris wheel
	local hub = CFrame.new(-70, 34, 0)
	for i = 0, 15 do
		local spin = hub * CFrame.Angles(0, 0, i * math.pi / 8)
		Build.part(park, {
			Size = Vector3.new(11.2, 1, 1),
			CFrame = spin * CFrame.new(0, 28, 0),
			Color = rgb(255, 190, 90),
			Material = Enum.Material.Neon,
		})
		if i % 2 == 0 then
			Build.part(park, {
				Size = Vector3.new(0.6, 28, 0.6),
				CFrame = spin * CFrame.new(0, 14, 0),
				Color = rgb(200, 200, 210),
				Material = Enum.Material.Metal,
			})
			local cabin = (spin * CFrame.new(0, 28, 0)).Position
			Build.part(park, {
				Size = Vector3.new(4, 4, 4),
				CFrame = CFrame.new(cabin - Vector3.new(0, 3, 0)),
				Color = i % 4 == 0 and rgb(190, 50, 60) or rgb(60, 110, 190),
			})
		end
	end
	for _, z in ipairs({ -4, 4 }) do
		box(park, f, -70, 0, z, 3, 34, 1.5, { Color = rgb(200, 200, 210), Material = Enum.Material.Metal })
	end

	-- Stalls and lamps along the path
	for i, z in ipairs({ 35, 10, -15 }) do
		for _, side in ipairs({ -1, 1 }) do
			local colour = (i + side) % 2 == 0 and rgb(200, 60, 60) or rgb(60, 130, 170)
			box(park, f, side * 22, 0, z, 10, 4, 6, { Color = rgb(120, 82, 52), Material = Enum.Material.WoodPlanks })
			box(park, f, side * 22, 9, z, 12, 1, 8, { Color = colour, Material = Enum.Material.Fabric })
			for _, x in ipairs({ -4.5, 4.5 }) do
				box(park, f, side * 22 + x, 4, z, 0.5, 5, 0.5, { Color = rgb(230, 230, 230) })
			end
			box(park, f, side * 9, 0, z + 10, 0.6, 12, 0.6, { Color = rgb(40, 40, 44), Material = Enum.Material.Metal })
			local bulb = box(park, f, side * 9, 12, z + 10, 1.6, 1.6, 1.6, {
				Color = rgb(255, 214, 140),
				Material = Enum.Material.Neon,
			})
			Build.light(bulb, rgb(255, 206, 130), 1.4, 26)
		end
	end

	-- The circus tent from outside
	for i = 0, 11 do
		local turn = CFrame.new(0, 0, -85) * CFrame.Angles(0, i * math.pi / 6, 0)
		local colour = i % 2 == 0 and rgb(150, 24, 34) or rgb(230, 220, 200)
		if i ~= 0 then
			box(park, turn, 0, 0, 28, 15.4, 22, 1, { Color = colour, Material = Enum.Material.Fabric })
		end
		Build.part(park, {
			Size = Vector3.new(15.4, 34, 1),
			CFrame = turn * CFrame.new(0, 30, 14) * CFrame.Angles(math.rad(-60), 0, 0),
			Color = colour,
			Material = Enum.Material.Fabric,
		})
	end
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
	local wall = { Color = rgb(96, 102, 104) }
	box(atrium, f, 0, -1, 0, 80, 1, 80, { Color = rgb(66, 70, 72), Material = Enum.Material.Slate })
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
	-- Containers to break line of sight and to dodge behind.
	for i, spot in ipairs({ { -40, -30 }, { 40, -30 }, { -40, 30 }, { 40, 30 } }) do
		box(arena, f, spot[1], 0, spot[2], 10, 10, 24, {
			Color = i % 2 == 0 and rgb(120, 50, 40) or rgb(50, 80, 100),
			Material = Enum.Material.CorrodedMetal,
		})
	end
	local gate = box(arena, f, 0, 0, -78, 24, 20, 2, { Color = rgb(120, 40, 34), Material = Enum.Material.DiamondPlate })
	Build.text(gate, Enum.NormalId.Back, "WAY OUT", rgb(255, 220, 140), rgb(60, 20, 18))
	World.ArenaGate = gate
end

function World.arenaSpawn(slot)
	return World.ArenaFrame * CFrame.new(slot * 6 - 15, 4, 60)
end

function World.setMood(mood)
	if mood == "Park" then
		Lighting.ClockTime = 17.6
		Lighting.Ambient = rgb(90, 76, 90)
		Lighting.OutdoorAmbient = rgb(120, 96, 104)
		Lighting.Brightness = 2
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
