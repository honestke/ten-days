-- Everything that is only there to be looked at: trees, tents, pipes, trim.
-- None of it can be touched, so it never changes how the game plays.
local Lighting = game:GetService("Lighting")

local Build = require(script.Parent.Build)

local Scenery = {}

local rgb = Color3.fromRGB
local decor, tube, rod, blob = Build.decor, Build.tube, Build.rod, Build.blob
local WARM = rgb(255, 206, 130)
local CREAM = rgb(236, 226, 204)
local RED = rgb(168, 32, 40)
local IRON = { Color = rgb(38, 40, 44), Material = Enum.Material.Metal }

-- The same "random" number every time, so the park never changes shape.
local function vary(seed, low, high)
	local n = math.sin(seed * 12.9898) * 43758.5453
	return low + (n - math.floor(n)) * (high - low)
end

-- Light --------------------------------------------------------------------

local air, sun, bloom

function Scenery.light(mood)
	if not air then
		air = Instance.new("Atmosphere")
		sun = Instance.new("SunRaysEffect")
		sun.Intensity = 0.08
		sun.Spread = 0.7
		sun.Parent = Lighting
		bloom = Instance.new("BloomEffect")
		bloom.Size = 26
		bloom.Threshold = 1.1
		bloom.Parent = Lighting
	end
	local park = mood == "Park"
	-- Indoors the plain black fog hides creatures better than haze would.
	air.Parent = park and Lighting or nil
	air.Density = 0.24
	air.Offset = 0.15
	air.Color = rgb(255, 214, 180)
	air.Decay = rgb(226, 150, 120)
	air.Glare = 0.35
	air.Haze = 1.1
	sun.Enabled = park
	bloom.Intensity = park and 0.3 or 0.35
	Lighting.EnvironmentDiffuseScale = park and 1 or 0
	Lighting.EnvironmentSpecularScale = park and 1 or 0.4
	Lighting.ShadowSoftness = 0.25
	Lighting.ExposureCompensation = park and 0.15 or 0
end

-- Outdoors ------------------------------------------------------------------

function Scenery.grounds()
	local terrain = workspace.Terrain
	local material = Enum.Material
	terrain:FillBlock(CFrame.new(0, -4, 0), Vector3.new(640, 8, 640), material.Grass)
	terrain:FillBlock(CFrame.new(0, -4, 12), Vector3.new(16, 8, 152), material.Cobblestone)
	terrain:FillCylinder(CFrame.new(-70, -4, 0), 8, 26, material.Cobblestone)
	terrain:FillCylinder(CFrame.new(64, -4, 8), 8, 22, material.Cobblestone)
	terrain:SetMaterialColor(material.Grass, rgb(104, 138, 66))
	terrain:SetMaterialColor(material.Cobblestone, rgb(150, 138, 124))
	-- Hills all round, well outside the walls of the park.
	for i = 1, 22 do
		local turn = i / 22 * math.pi * 2
		local radius, away = vary(i, 46, 66), vary(i + 40, 205, 235)
		terrain:FillBall(Vector3.new(math.cos(turn) * away, -radius * 0.62, math.sin(turn) * away), radius, material.Grass)
	end
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.62
	clouds.Density = 0.5
	clouds.Color = rgb(255, 214, 200)
	clouds.Parent = terrain
	workspace.GlobalWind = Vector3.new(7, 0, 4)
end

local function tree(parent, x, z, seed)
	local height = vary(seed, 13, 21)
	local lean = vary(seed + 1, -1.5, 1.5)
	local crown = Vector3.new(x + lean, height, z + lean)
	local bark = { Color = rgb(84, 62, 46), Material = Enum.Material.Wood }
	rod(parent, Vector3.new(x, -1, z), crown, vary(seed + 2, 1.6, 2.4), bark)
	for i = 1, 3 do
		local turn = i * 2.1 + seed
		local branch = crown + Vector3.new(math.cos(turn) * 5, vary(seed + i, 0, 3), math.sin(turn) * 5)
		rod(parent, Vector3.new(x + lean * 0.6, height * 0.6, z + lean * 0.6), branch, 0.8, bark)
	end
	for i = 1, 6 do
		local turn = i * 1.05 + seed
		local out = i == 6 and 0 or vary(seed + i * 3, 3, 5.5)
		local wide = vary(seed + i * 7, 8, 11.5)
		local shade = vary(seed + i * 5, -14, 14)
		blob(
			parent,
			CFrame.new(crown + Vector3.new(math.cos(turn) * out, i == 6 and 4.5 or vary(seed + i, -1, 3), math.sin(turn) * out)),
			Vector3.new(wide, wide * 0.72, wide),
			{ Color = rgb(98 + shade, 140 + shade, 66), Material = Enum.Material.LeafyGrass, CastShadow = i % 2 == 0 }
		)
	end
end

function Scenery.woods(parent)
	for i = 1, 44 do
		local turn = i / 44 * math.pi * 2
		local away = vary(i, 150, 176)
		tree(parent, math.cos(turn) * away, math.sin(turn) * away, i)
	end
	-- A few inside the park, away from the path and the rides.
	for i, at in ipairs({ { -112, 70 }, { -100, 96 }, { 108, 84 }, { 92, 104 }, { 110, -50 }, { -112, -66 }, { 84, -100 }, { -86, -108 }, { -52, 60 }, { 50, 62 } }) do
		tree(parent, at[1], at[2], 60 + i)
	end
	for i = 1, 26 do
		local side = i % 2 == 0 and 1 or -1
		local wide = vary(i + 90, 3.5, 6)
		blob(parent, CFrame.new(side * vary(i + 70, 32, 46), 0.8, vary(i + 80, -40, 100)), Vector3.new(wide, wide * 0.7, wide), {
			Color = rgb(88, 128, 60),
			Material = Enum.Material.LeafyGrass,
		})
	end
end

-- A sagging line of bulbs between two points.
function Scenery.bulbs(parent, a, b, count, sag)
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a + (b - a) * t - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		rod(parent, last, at, 0.1, { Color = rgb(24, 22, 24), CastShadow = false })
		if i < count then
			blob(parent, CFrame.new(at - Vector3.new(0, 0.35, 0)), Vector3.new(0.55, 0.7, 0.55), {
				Color = WARM,
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
		end
		last = at
	end
end

function Scenery.streetLamp(parent, x, z)
	tube(parent, CFrame.new(x, 0, z), 0, 0, 0, 1, 1.7, IRON)
	tube(parent, CFrame.new(x, 0, z), 0, 1, 0, 0.5, 1.2, IRON)
	tube(parent, CFrame.new(x, 0, z), 0, 0, 0, 12, 0.5, IRON)
	tube(parent, CFrame.new(x, 0, z), 0, 11.6, 0, 0.4, 1.8, IRON)
	tube(parent, CFrame.new(x, 0, z), 0, 14, 0, 0.35, 2.4, IRON)
	blob(parent, CFrame.new(x, 14.6, z), Vector3.new(1.2, 1.2, 1.2), IRON)
	local glass = blob(parent, CFrame.new(x, 13, z), Vector3.new(1.9, 2.2, 1.9), {
		Color = WARM,
		Material = Enum.Material.Neon,
		CastShadow = false,
	})
	Build.light(glass, WARM, 0.7, 26)
end

-- A stall with a striped awning. Its counter is built by World.
function Scenery.stall(parent, x, z, colour, seed)
	local frame = CFrame.new(x, 0, z)
	local wood = { Color = rgb(132, 92, 60), Material = Enum.Material.WoodPlanks }
	decor(parent, frame, 0, 4, 0, 10.8, 0.4, 6.8, wood)
	for _, px in ipairs({ -4.8, 4.8 }) do
		for _, pz in ipairs({ -2.8, 2.8 }) do
			tube(parent, frame, px, 0, pz, 9.4, 0.45, { Color = CREAM, Material = Enum.Material.Wood })
		end
	end
	for i = 0, 7 do
		local stripe = { Color = i % 2 == 0 and colour or CREAM, Material = Enum.Material.Fabric }
		local sx = -5.25 + i * 1.5
		for _, side in ipairs({ -1, 1 }) do
			Build.loose(parent, Vector3.new(1.5, 0.2, 5), frame * CFrame.new(sx, 10.2, side * 2.2) * CFrame.Angles(side * 0.42, 0, 0), stripe)
			tube(parent, frame * CFrame.new(sx, 8.7, side * 4.45) * CFrame.Angles(math.pi / 2, 0, 0), 0, -0.1, 0, 0.2, 1.5, stripe)
		end
	end
	for i = 1, 5 do
		local wide = vary(seed + i, 0.8, 1.4)
		blob(parent, frame * CFrame.new(-4.4 + i * 1.5, 4.4 + wide / 2, vary(seed + i * 2, -1.8, 1.8)), Vector3.new(wide, wide, wide), {
			Color = rgb(math.floor(vary(seed + i, 120, 240)), math.floor(vary(seed + i + 9, 80, 200)), math.floor(vary(seed + i + 17, 60, 200))),
			Material = Enum.Material.Fabric,
		})
	end
	tube(parent, frame, 6.6, 0, 2, 3, 2.4, { Color = rgb(108, 74, 48), Material = Enum.Material.WoodPlanks })
	tube(parent, frame, 6.6, 0.6, 2, 0.25, 2.5, IRON)
	tube(parent, frame, 6.6, 2.2, 2, 0.25, 2.5, IRON)
end

-- A round striped roof with a flag, sagging the way real canvas does.
function Scenery.canopy(parent, frame, radius, low, high, segments, colour)
	local function ring(t)
		return radius * (1 - t), low + (high - low) * (t * 0.55 + t * t * 0.45)
	end
	for i = 0, segments - 1 do
		local a, b = i / segments * math.pi * 2, (i + 1) / segments * math.pi * 2
		local stripe = { Color = i % 2 == 0 and colour or CREAM, Material = Enum.Material.Fabric }
		local function point(turn, r, y)
			return (frame * CFrame.new(math.sin(turn) * r, y, math.cos(turn) * r)).Position
		end
		for step = 0, 2 do
			local r1, y1 = ring(step / 3)
			local r2, y2 = ring((step + 1) / 3)
			Build.triangle(parent, point(a, r1, y1), point(b, r1, y1), point(a, r2, y2), stripe)
			if step < 2 then
				Build.triangle(parent, point(b, r1, y1), point(b, r2, y2), point(a, r2, y2), stripe)
			end
		end
		-- The scalloped edge.
		Build.triangle(parent, point(a, radius, low), point(b, radius, low), point((a + b) / 2, radius, low - radius * 0.09), stripe)
	end
	local top = (frame * CFrame.new(0, high, 0)).Position
	rod(parent, top - Vector3.new(0, 1, 0), top + Vector3.new(0, 5, 0), 0.35, IRON)
	Build.triangle(parent, top + Vector3.new(0, 5, 0), top + Vector3.new(0, 3, 0), top + Vector3.new(4, 4, 0), { Color = colour, Material = Enum.Material.Fabric })
end

function Scenery.bigTop(parent, frame)
	Scenery.canopy(parent, frame, 31, 21, 46, 24, RED)
	for i = 0, 23 do
		local turn = (i + 0.5) / 24 * math.pi * 2
		if math.cos(turn) < 0.94 then
			tube(parent, frame * CFrame.Angles(0, turn, 0), 0, 0, 28.6, 21.5, 0.7, { Color = rgb(196, 152, 74), Material = Enum.Material.Metal })
		end
		if i % 3 == 0 then
			local out = frame * CFrame.Angles(0, turn, 0)
			rod(parent, (out * CFrame.new(0, 21, 30)).Position, (out * CFrame.new(0, 0, 41)).Position, 0.18, { Color = CREAM, Material = Enum.Material.Fabric })
		end
	end
	local top = (frame * CFrame.new(0, 44, 0)).Position
	for i = 1, 6 do
		local turn = CFrame.Angles(0, (i - 3.5) * 0.36, 0)
		Scenery.bulbs(parent, top, (frame * turn * CFrame.new(0, 13, 48)).Position, 14, 5)
	end
end

local function horse(parent, frame, colour)
	local coat = { Color = CREAM, Material = Enum.Material.SmoothPlastic, Reflectance = 0.05 }
	local trim = { Color = colour, Material = Enum.Material.SmoothPlastic, Reflectance = 0.05 }
	blob(parent, frame * CFrame.new(0, 3.6, 0), Vector3.new(1.5, 1.7, 3.6), coat)
	rod(parent, (frame * CFrame.new(0, 3.9, -1.2)).Position, (frame * CFrame.new(0, 5.6, -2.1)).Position, 0.9, coat)
	blob(parent, frame * CFrame.new(0, 5.8, -2.6) * CFrame.Angles(0.5, 0, 0), Vector3.new(0.8, 0.9, 1.7), coat)
	blob(parent, frame * CFrame.new(0, 5.1, -1.3) * CFrame.Angles(-0.5, 0, 0), Vector3.new(0.35, 2.4, 0.9), trim)
	blob(parent, frame * CFrame.new(0, 4.2, 0.1), Vector3.new(1.6, 0.9, 1.4), trim)
	blob(parent, frame * CFrame.new(0, 3.4, 2) * CFrame.Angles(0.4, 0, 0), Vector3.new(0.5, 2, 0.6), trim)
	for i, at in ipairs({ { -0.45, -1.1 }, { 0.45, -1.1 }, { -0.45, 1.1 }, { 0.45, 1.1 } }) do
		local reach = at[2] + (i % 2 == 0 and 0.6 or -0.5)
		rod(parent, (frame * CFrame.new(at[1], 3.2, at[2])).Position, (frame * CFrame.new(at[1], 1.6, reach)).Position, 0.4, coat)
	end
end

function Scenery.carousel(parent, x, z)
	local frame = CFrame.new(x, 0, z)
	local gold = { Color = rgb(206, 160, 78), Material = Enum.Material.Metal }
	tube(parent, frame, 0, 0, 0, 1, 30, { Color = rgb(128, 84, 56), Material = Enum.Material.WoodPlanks, CanCollide = true })
	tube(parent, frame, 0, 0.2, 0, 0.5, 30.4, gold)
	tube(parent, frame, 0, 1, 0, 11, 6, { Color = RED })
	tube(parent, frame, 0, 6, 0, 0.6, 6.4, gold)
	Scenery.canopy(parent, frame, 16, 12, 20, 16, rgb(44, 104, 128))
	local colours = { RED, rgb(44, 104, 128), rgb(206, 160, 78) }
	for i = 0, 7 do
		local spoke = frame * CFrame.Angles(0, i * math.pi / 4, 0)
		tube(parent, spoke, 0, 1, 10.5, 11.5, 0.3, gold)
		horse(parent, spoke * CFrame.new(0, i % 2 == 0 and 0.6 or 1.5, 10.5) * CFrame.Angles(0, math.pi / 2, 0), colours[i % 3 + 1])
		blob(parent, spoke * CFrame.new(0, 11.4, 15.6), Vector3.new(0.8, 0.8, 0.8), { Color = WARM, Material = Enum.Material.Neon })
	end
	local glow = tube(parent, frame, 0, 11.6, 0, 0.4, 7, { Color = WARM, Material = Enum.Material.Neon })
	Build.light(glow, WARM, 0.6, 30)
end

function Scenery.ferrisWheel(parent, x, z)
	local hub = CFrame.new(x, 34, z)
	local white = { Color = rgb(222, 220, 214), Material = Enum.Material.Metal }
	local cabins = { RED, rgb(44, 104, 128), rgb(206, 160, 78), rgb(92, 120, 70) }
	local function rim(turn, radius, side)
		return (hub * CFrame.Angles(0, 0, turn) * CFrame.new(0, radius, side)).Position
	end
	for i = 0, 23 do
		local a, b = i / 24 * math.pi * 2, (i + 1) / 24 * math.pi * 2
		for _, side in ipairs({ -2.6, 2.6 }) do
			rod(parent, rim(a, 28, side), rim(b, 28, side), 0.6, white)
			rod(parent, rim(a, 24, side), rim(b, 24, side), 0.35, white)
			rod(parent, rim(a, 28, side), rim(b, 24, side), 0.25, white)
			blob(parent, CFrame.new(rim(a, 28, side * 1.18)), Vector3.new(0.8, 0.8, 0.8), {
				Color = i % 2 == 0 and WARM or rgb(255, 120, 110),
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
			if i % 2 == 0 then
				rod(parent, rim(a, 0, side), rim(a, 28, side), 0.3, white)
			end
		end
		if i % 2 == 0 then
			local at = CFrame.new(rim(a, 28, 0) - Vector3.new(0, 3.6, 0))
			local paint = { Color = cabins[i / 2 % 4 + 1], Material = Enum.Material.SmoothPlastic, Reflectance = 0.08 }
			rod(parent, rim(a, 28, -2.6), rim(a, 28, 2.6), 0.4, IRON)
			tube(parent, at, 0, -2, 0, 2, 4.2, paint)
			blob(parent, at * CFrame.new(0, -2, 0), Vector3.new(4.2, 1.6, 4.2), paint)
			blob(parent, at * CFrame.new(0, 2.4, 0), Vector3.new(4.8, 1.8, 4.8), paint)
			for corner = 0, 5 do
				tube(parent, at * CFrame.Angles(0, corner * math.pi / 3, 0), 0, -0.2, 1.85, 2.8, 0.3, white)
			end
		end
	end
	rod(parent, (hub * CFrame.new(0, 0, -5)).Position, (hub * CFrame.new(0, 0, 5)).Position, 3, IRON)
	for _, side in ipairs({ -4.6, 4.6 }) do
		for _, foot in ipairs({ -13, 13 }) do
			rod(parent, Vector3.new(x + foot, 0, z + side * 1.3), Vector3.new(x, 34, z + side), 1.3, white)
			tube(parent, CFrame.new(x + foot, 0, z + side * 1.3), 0, 0, 0, 1, 4, { Color = rgb(120, 116, 110) })
		end
	end
end

-- Indoors -------------------------------------------------------------------

-- Pipes and beams under a ceiling, running along z.
function Scenery.ceiling(parent, frame, x, height, from, to, colour)
	for i, offset in ipairs({ 0, 0.9, 1.6 }) do
		local thick = i == 1 and 0.8 or 0.4
		rod(parent, (frame * CFrame.new(x + offset, height, from)).Position, (frame * CFrame.new(x + offset, height, to)).Position, thick, {
			Color = i == 2 and rgb(120, 52, 40) or colour,
			Material = i == 2 and Enum.Material.CorrodedMetal or Enum.Material.Metal,
			CastShadow = false,
		})
	end
	local step = from < to and 12 or -12
	for z = from + step / 2, to, step do
		tube(parent, frame * CFrame.new(x, height, z) * CFrame.Angles(math.pi / 2, 0, 0), 0, -0.2, 0, 0.4, 1.2, {
			Color = rgb(56, 58, 60),
			Material = Enum.Material.Metal,
			CastShadow = false,
		})
	end
end

-- Tiles to waist height with a rail above and a skirting board below. Give it
-- a wall's own size and it shows on both faces.
function Scenery.dado(parent, frame, x, z, w, d, colour)
	local thin = { CastShadow = false }
	local function band(y, h, extra, tint, material)
		thin.Color, thin.Material = tint, material
		local along = w > d
		decor(parent, frame, x, y, z, along and w - 0.04 or w + extra, h, along and d + extra or d - 0.04, thin)
	end
	band(0.7, 3.6, 0.12, colour, Enum.Material.CeramicTiles)
	band(4.3, 0.3, 0.3, rgb(58, 56, 54), Enum.Material.Wood)
	band(0, 0.7, 0.3, rgb(42, 42, 44), Enum.Material.Rubber)
end

-- A pool of something green at the bottom of a pit.
function Scenery.sludge(parent, frame, x, y, z, w, d)
	decor(parent, frame, x, y, z, w, 0.6, d, {
		Color = rgb(44, 84, 34),
		Material = Enum.Material.Glass,
		Transparency = 0.12,
		Reflectance = 0.12,
	})
	for i = 1, 12 do
		local wide = vary(i, 1, 3.4)
		blob(parent, frame * CFrame.new(x + vary(i + 20, -w / 2 + 2, w / 2 - 2), y + 0.6, z + vary(i + 30, -d / 2 + 2, d / 2 - 2)), Vector3.new(wide, wide * 0.35, wide), {
			Color = rgb(98, 150, 54),
			Material = Enum.Material.SmoothPlastic,
			Reflectance = 0.1,
			CastShadow = false,
		})
	end
	for _, side in ipairs({ -1, 1 }) do
		local source = decor(parent, frame, x, y + 1, z + side * d / 4, 1, 1, 1, { Transparency = 1 })
		Build.light(source, rgb(120, 190, 80), 0.7, 24)
		local mist = Build.gas(source, rgb(130, 190, 100), 5)
		mist.Lifetime = NumberRange.new(5, 8)
		mist.Speed = NumberRange.new(0.5, 1.5)
		mist.Size = NumberSequence.new(7, 14)
		mist.Transparency = NumberSequence.new(0.86, 1)
		mist.SpreadAngle = Vector2.new(80, 80)
		mist.Enabled = true
	end
end

-- Dresses a solid box as a table: the box is still what you bump into.
function Scenery.table(parent, solid, w, h, d, wooden)
	local frame = solid.CFrame * CFrame.new(0, -h / 2, 0)
	solid.Transparency = 1
	local top = wooden and { Color = rgb(112, 78, 52), Material = Enum.Material.WoodPlanks } or { Color = rgb(158, 164, 166), Material = Enum.Material.Metal, Reflectance = 0.08 }
	local leg = wooden and { Color = rgb(78, 54, 38), Material = Enum.Material.Wood } or IRON
	decor(parent, frame, 0, h - 0.3, 0, w, 0.3, d, top)
	decor(parent, frame, 0, h - 0.8, 0, w - 0.6, 0.5, d - 0.6, leg)
	decor(parent, frame, 0, 0.7, 0, w - 0.6, 0.2, d - 0.6, leg)
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			tube(parent, frame, x * (w / 2 - 0.35), 0, z * (d / 2 - 0.35), h - 0.3, 0.35, leg)
		end
	end
end

-- Doors, vents and handles on both long faces of a cabinet or locker.
function Scenery.cabinet(parent, solid, w, h, d, colour)
	local frame = solid.CFrame * CFrame.new(0, -h / 2, 0)
	local door = { Color = colour, Material = Enum.Material.Metal, CastShadow = false }
	for _, side in ipairs({ -1, 1 }) do
		for _, half in ipairs({ -1, 1 }) do
			local x = half * w / 4
			local z = side * (d / 2 + 0.06)
			decor(parent, frame, x, 0.3, z, w / 2 - 0.16, h - 0.6, 0.12, door)
			decor(parent, frame, x - half * (w / 4 - 0.35), h * 0.45, z + side * 0.12, 0.14, 0.9, 0.16, { Color = rgb(190, 190, 186), Material = Enum.Material.Metal, CastShadow = false })
			for i = 1, 3 do
				decor(parent, frame, x, h - 0.7 - i * 0.3, z + side * 0.07, w / 2 - 0.8, 0.1, 0.06, { Color = rgb(22, 24, 26), CastShadow = false })
			end
		end
	end
	decor(parent, frame, 0, h, 0, w + 0.3, 0.2, d + 0.3, door)
end

function Scenery.bed(parent, solid, w, h, d)
	local frame = solid.CFrame * CFrame.new(0, -h / 2, 0)
	solid.Transparency = 1
	decor(parent, frame, 0, 0.9, 0, w, 0.3, d, IRON)
	decor(parent, frame, 0, 1.2, 0, w - 0.2, 0.8, d - 0.2, { Color = rgb(204, 200, 188), Material = Enum.Material.Fabric })
	decor(parent, frame, 0, 1.3, d * 0.17, w + 0.1, 0.85, d * 0.62, { Color = rgb(92, 104, 112), Material = Enum.Material.Fabric })
	blob(parent, frame * CFrame.new(0, 2.15, -d / 2 + 1.1), Vector3.new(w * 0.72, 0.7, 1.5), { Color = rgb(226, 222, 212), Material = Enum.Material.Fabric })
	for _, x in ipairs({ -w / 2, w / 2 }) do
		tube(parent, frame, x, 0, -d / 2, 3.8, 0.25, IRON)
		tube(parent, frame, x, 0, d / 2, 2.8, 0.25, IRON)
	end
	for i = 1, 3 do
		rod(parent, (frame * CFrame.new(-w / 2, 1.6 + i * 0.7, -d / 2)).Position, (frame * CFrame.new(w / 2, 1.6 + i * 0.7, -d / 2)).Position, 0.16, IRON)
	end
end

function Scenery.capsule(parent, frame, x, z)
	tube(parent, frame, x, 0, z, 0.7, 4.4, IRON)
	tube(parent, frame, x, 8.4, z, 0.8, 4.4, IRON)
	tube(parent, frame, x, 9.2, z, 4.8, 0.8, IRON)
	tube(parent, frame, x, 0.7, z, 0.15, 4, { Color = rgb(150, 255, 220), Material = Enum.Material.Neon })
	-- Somebody is in there.
	local shade = { Color = rgb(40, 74, 66), Material = Enum.Material.SmoothPlastic }
	blob(parent, frame * CFrame.new(x, 6.6, z), Vector3.new(1.1, 1.3, 1.1), shade)
	blob(parent, frame * CFrame.new(x, 4.7, z), Vector3.new(1.8, 2.8, 1.2), shade)
	blob(parent, frame * CFrame.new(x, 2.5, z), Vector3.new(1.2, 3, 1), shade)
end

-- Corrugated sides for a shipping container.
function Scenery.container(parent, frame, w, h, d, colour)
	local rib = { Color = colour, Material = Enum.Material.CorrodedMetal, CastShadow = false }
	for z = -d / 2 + 1, d / 2 - 1, 1.6 do
		for _, side in ipairs({ -1, 1 }) do
			decor(parent, frame, side * (w / 2 + 0.1), 0.4, z, 0.3, h - 0.8, 0.8, rib)
		end
	end
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			decor(parent, frame, x * w / 2, 0, z * d / 2, 0.8, h + 0.1, 0.8, IRON)
		end
	end
end

return Scenery
