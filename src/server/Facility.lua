-- The four wings behind the atrium: cafeteria, laboratories, security and
-- dormitories. Each is two corridors with three rooms between them and three
-- more beyond, so there is always a second way round.
--
-- It also builds the walking graph creatures use, and lists every place where
-- something can be put.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rules = require(ReplicatedStorage.Shared.Rules)
local Build = require(script.Parent.Build)
local Scenery = require(script.Parent.Scenery)
local World = require(script.Parent.World)

local Facility = {
	Nodes = {},
	Rooms = {},
	Spots = {},
	Lockers = {},
	Beds = {},
	Lamps = {},
	Cameras = {},
	Capsules = {},
	Entrances = {},
	Prompts = {},
}

local rgb = Color3.fromRGB
local box = Build.box
local HEIGHT = 14

local ZONES = {
	{
		name = "Cafeteria",
		dado = rgb(146, 96, 50),
		wall = rgb(150, 146, 128),
		rooms = { "Dining hall", "Kitchen", "Cold store", "Staff canteen", "Pantry", "Loading bay" },
		loot = { "Food", "Food", "Food", "Food", "Food", "Tools" },
	},
	{
		name = "Laboratories",
		dado = rgb(70, 116, 118),
		wall = rgb(156, 170, 172),
		rooms = { "Medical room", "Serum lab", "Capsule hall", "Surgery", "Research office", "Restricted lab" },
		loot = { "Medical", "Lab", "Lab", "Medical", "Lab", "Lab" },
	},
	{
		name = "Security",
		dado = rgb(58, 70, 88),
		wall = rgb(104, 112, 120),
		rooms = { "Guard post", "Surveillance room", "Detention", "Armoury", "Power station", "Gate control" },
		loot = { "Tools", "Tools", "Medical", "Tools", "Tools", "Tools" },
	},
	{
		name = "Dormitories",
		dado = rgb(104, 66, 54),
		wall = rgb(138, 122, 112),
		rooms = { "Dormitory A", "Dormitory B", "Washroom", "Common room", "Store room", "Chapel" },
		loot = { "Food", "Medical", "Medical", "Food", "Tools", "Medical" },
	},
}

local folder

local function node(frame, x, z, room)
	local index = #Facility.Nodes + 1
	Facility.Nodes[index] = { position = (frame * CFrame.new(x, 3, z)).Position, links = {}, room = room }
	return index
end

local function link(a, b)
	table.insert(Facility.Nodes[a].links, b)
	table.insert(Facility.Nodes[b].links, a)
end

-- A wall along z at a fixed x, with 9-wide doorways at the given z values.
local function sideWall(frame, x, doors, props, dado)
	local from = 0
	for _, door in ipairs(doors) do
		local top = door + 4.5
		box(folder, frame, x, 0, (from + top) / 2, 1, HEIGHT, from - top, props)
		Scenery.dado(folder, frame, x, (from + top) / 2, 1, from - top, dado)
		for _, z in ipairs({ top, door - 4.5 }) do
			Build.decor(folder, frame, x, 0, z, 1.5, 10.3, 0.5, { Color = rgb(62, 64, 66), Material = Enum.Material.Metal })
		end
		box(folder, frame, x, 10, door, 1, HEIGHT - 10, 9, props)
		from = door - 4.5
	end
	box(folder, frame, x, 0, (from - 111) / 2, 1, HEIGHT, from + 111, props)
	Scenery.dado(folder, frame, x, (from - 111) / 2, 1, from + 111, dado)
end

local function lamp(frame, x, z, colour, range)
	local part = Build.lamp(folder, frame, x, HEIGHT - 0.5, z, colour, 1.5, range)
	table.insert(Facility.Lamps, part)
end

local function furnish(zone, index, frame, cx, cz, width)
	local name = ZONES[zone].rooms[index]
	local room = {
		name = name,
		zone = zone,
		index = index,
		centre = (frame * CFrame.new(cx, 3, cz)).Position,
		frame = frame * CFrame.new(cx, 0, cz),
		loot = ZONES[zone].loot[index],
	}
	table.insert(Facility.Rooms, room)
	local f = room.frame
	local halfX, halfZ = width / 2, 18

	-- Furniture stays in the corners, so the middle of the room is always clear.
	local steel = { Color = rgb(122, 128, 132), Material = Enum.Material.Metal }
	local wood = { Color = rgb(96, 68, 46), Material = Enum.Material.WoodPlanks }
	local style = zone == 4 and wood or steel
	local spots = {}
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs(name == "Capsule hall" and { 1 } or { -1, 1 }) do
			local x, z = sx * (halfX - 5), sz * (halfZ - 4)
			Scenery.table(folder, box(folder, f, x, 0, z, 6, 3, 3, style), 6, 3, 3, zone == 4)
			local cabinet = box(folder, f, sx * (halfX - 11), 0, sz * (halfZ - 2.6), 4, 6, 2, style)
			Scenery.cabinet(folder, cabinet, 4, 6, 2, zone == 4 and rgb(112, 78, 52) or rgb(142, 150, 152))
			table.insert(spots, f * CFrame.new(x - sx * 1.5, 3, z))
			table.insert(spots, f * CFrame.new(x + sx * 1.5, 3, z))
		end
	end
	for _, spot in ipairs(spots) do
		table.insert(Facility.Spots, { cf = spot, room = room })
	end

	-- One hiding place per room.
	local locker = box(folder, f, 0, 0, halfZ - 2.2, 4, 8, 3, { Color = rgb(58, 74, 88), Material = Enum.Material.Metal })
	Scenery.cabinet(folder, locker, 4, 8, 3, rgb(66, 86, 102))
	table.insert(Facility.Lockers, { part = locker, out = f * CFrame.new(0, 4, halfZ - 7) })

	local plate = box(folder, f, 0, 10, -halfZ + 1, 12, 2, 0.3, { Color = rgb(20, 20, 20) })
	Build.text(plate, Enum.NormalId.Back, string.upper(name), rgb(255, 196, 90))
	lamp(f, 0, 0, zone == 1 and rgb(255, 226, 180) or rgb(206, 226, 228), 30)

	if name == "Capsule hall" then
		for i = 1, 6 do
			local x = -15 + (i - 1) * 6
			local glass = box(folder, f, x, 0.5, -halfZ + 3.5, 3.6, 8, 3.6, {
				Color = rgb(110, 220, 190),
				Material = Enum.Material.Glass,
				Transparency = 0.55,
			})
			Scenery.capsule(folder, f, x, -halfZ + 3.5)
			Build.light(glass, rgb(110, 230, 190), 0.6, 10)
			table.insert(Facility.Capsules, { glass = glass, spawn = (f * CFrame.new(x, 3, -halfZ + 8)).Position })
		end
	elseif zone == 4 and (index <= 2) then
		for _, x in ipairs({ -4, 4 }) do
			local bed = box(folder, f, x, 0, -halfZ + 5, 4, 2, 7, { Color = rgb(150, 150, 160), Material = Enum.Material.Fabric })
			Scenery.bed(folder, bed, 4, 2, 7)
			table.insert(Facility.Beds, bed)
		end
	elseif name == "Chapel" then
		box(folder, f, 0, 0, -halfZ + 3, 8, 4, 2, wood)
	end
	return room
end

local function buildZone(zone)
	local theme = ZONES[zone]
	local frame = World.wingFrame(zone) * CFrame.new(26, 0, -40)
	local wall = { Color = theme.wall, Material = Enum.Material.Plaster }
	local floor = { Color = rgb(104, 108, 108), Material = zone == 4 and Enum.Material.WoodPlanks or Enum.Material.CeramicTiles }
	box(folder, frame, 49, -1, -55.5, 112, 1, 111, floor)
	box(folder, frame, 49, HEIGHT, -55.5, 112, 1, 111, { Color = rgb(44, 46, 48) })
	box(folder, frame, -6.5, 0, -55.5, 1, HEIGHT, 111, wall)
	box(folder, frame, 104.5, 0, -55.5, 1, HEIGHT, 111, wall)
	box(folder, frame, 49, 0, -111, 112, HEIGHT, 1, wall)
	-- The atrium's own wall closes the front as far as x = 14.
	box(folder, frame, 59, 0, -0.5, 91, HEIGHT, 1, wall)

	for _, x in ipairs({ -5.4, 51 }) do
		Scenery.ceiling(folder, frame, x, HEIGHT - 0.9, -1, -110, rgb(104, 108, 110))
	end

	local rows = { -18.5, -55.5, -92.5 }
	sideWall(frame, 6.5, rows, wall, theme.dado)
	sideWall(frame, 49.5, rows, wall, theme.dado)
	sideWall(frame, 62.5, rows, wall, theme.dado)
	for _, z in ipairs({ -37, -74 }) do
		box(folder, frame, 28, 0, z, 42, HEIGHT, 1, wall)
		box(folder, frame, 83.5, 0, z, 41, HEIGHT, 1, wall)
		Scenery.dado(folder, frame, 28, z, 42, 1, theme.dado)
		Scenery.dado(folder, frame, 83.5, z, 41, 1, theme.dado)
	end

	local entry = node(frame, 0, 4)
	local near, far = {}, {}
	for row, z in ipairs(rows) do
		near[row] = node(frame, 0, z)
		far[row] = node(frame, 56, z)
		link(near[row], row == 1 and entry or near[row - 1])
		if row > 1 then
			link(far[row], far[row - 1])
		end
		local a = furnish(zone, row, frame, 28, z, 42)
		local b = furnish(zone, row + 3, frame, 83.5, z, 41)
		a.node, b.node = node(frame, 28, z, a), node(frame, 83.5, z, b)
		link(near[row], a.node)
		link(a.node, far[row])
		link(far[row], b.node)
		lamp(frame, 0, z, theme.wall, 26)
		lamp(frame, 56, z, theme.wall, 26)
	end

	-- The zone's shutter: open until a lockdown.
	local shutter = box(folder, frame, 0, 12.5, 0, 12, 12, 0.6, { Color = rgb(90, 40, 36), Material = Enum.Material.DiamondPlate })
	shutter.CanCollide = false
	shutter.Transparency = 1
	table.insert(Facility.Entrances, { part = shutter, open = shutter.CFrame, shut = frame * CFrame.new(0, 6, 0) })

	-- A camera at the end of each corridor.
	for i, x in ipairs({ 0, 56 }) do
		local body = box(folder, frame, x, 11, -108, 1.4, 1.4, 2, { Color = rgb(30, 32, 34), Material = Enum.Material.Metal })
		local eye = box(folder, frame, x, 11.4, -106.8, 0.6, 0.6, 0.3, { Color = rgb(255, 40, 30), Material = Enum.Material.Neon })
		table.insert(Facility.Cameras, { part = body, eye = eye, frame = frame * CFrame.new(x, 11, -106), phase = zone + i * 2 })
	end
	return entry
end

function Facility.room(name)
	for _, room in ipairs(Facility.Rooms) do
		if room.name == name then
			return room
		end
	end
	error("No room called " .. name)
end

-- The closest waypoint that can be walked to in a straight line. The closest
-- of all is often on the other side of a wall.
function Facility.nearestNode(position)
	local near = {}
	for index, n in ipairs(Facility.Nodes) do
		local distance = (n.position - position).Magnitude
		if distance < 60 then
			table.insert(near, { index = index, distance = distance })
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local from = Vector3.new(position.X, 3.5, position.Z)
	for _, entry in ipairs(near) do
		local to = Facility.Nodes[entry.index].position
		if not workspace:Raycast(from, Vector3.new(to.X, 3.5, to.Z) - from, Facility.Solid) then
			return entry.index
		end
	end
	return near[1] and near[1].index or 1
end

function Facility.route(from, to)
	return Rules.route(Facility.Nodes, from, to)
end

-- Something to press, standing on a desk against the far side of a room.
local function console(name, roomName, action, object, hold, colour, text)
	local room = Facility.room(roomName)
	local desk = box(folder, room.frame, 8, 0, 11, 5, 3, 2.5, { Color = rgb(50, 54, 58), Material = Enum.Material.Metal })
	local screen = box(folder, room.frame, 8, 3, 11.4, 4, 3, 0.4, { Color = colour })
	Build.text(screen, Enum.NormalId.Front, text, colour, rgb(12, 14, 16))
	Facility.Prompts[name] = Build.prompt(desk, action, object, hold)
	return desk
end

function Facility.setPower(on)
	for _, part in ipairs(Facility.Lamps) do
		part.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		local light = part:FindFirstChildOfClass("PointLight")
		light.Enabled = on
	end
end

function Facility.setShutters(shut)
	for _, entrance in ipairs(Facility.Entrances) do
		entrance.part.CFrame = shut and entrance.shut or entrance.open
		entrance.part.CanCollide = shut
		entrance.part.Transparency = shut and 0 or 1
	end
end

function Facility.build()
	folder = Instance.new("Folder")
	folder.Name = "Facility"
	local hub = {}
	local entries = {}
	for zone = 1, 4 do
		-- Around the pillar in the middle of the atrium.
		hub[zone] = node(World.wingFrame(zone), 18, -18)
		entries[zone] = buildZone(zone)
		-- Nudge the entry node into the atrium side of the doorway.
		link(hub[zone], entries[zone])
	end
	for zone = 1, 4 do
		link(hub[zone], hub[zone % 4 + 1])
	end
	Facility.Hub = hub

	console("Cameras", "Surveillance room", "Loop the feeds", "Camera console", 3, rgb(120, 200, 255), "CAMERAS\nLIVE")
	console("Power", "Power station", "Shut down", "Main supply", 5, rgb(255, 170, 60), "MAIN SUPPLY\nCAPSULE HOLD ON")
	console("Radio", "Research office", "Send documents", "Radio set", 3, rgb(150, 255, 160), "OUTSIDE LINE")
	console("Gate", "Gate control", "Open the gate", "Final gate", 4, rgb(255, 90, 80), "FINAL GATE\n6 KEYS")

	-- The restricted lab needs a keycard, or a very strong shoulder.
	local lab = Facility.room("Restricted lab")
	local door = box(folder, lab.frame, -21, 0, 0, 1.2, 10, 9, { Color = rgb(140, 40, 34), Material = Enum.Material.DiamondPlate })
	Build.text(door, Enum.NormalId.Left, "RESTRICTED", rgb(255, 210, 90), rgb(90, 24, 20))
	Facility.Restricted = door
	Facility.Prompts.Restricted = Build.prompt(door, "Unlock", "Restricted lab", 1)

	-- Detention: a small cage in the middle of the room.
	local cell = Facility.room("Detention")
	local bars = { Color = rgb(70, 74, 78), Material = Enum.Material.Metal, Transparency = 0.35 }
	local cage = cell.frame * CFrame.new(0, 0, -11.5)
	box(folder, cage, -4, 0, 0, 0.4, 9, 8, bars)
	box(folder, cage, 4, 0, 0, 0.4, 9, 8, bars)
	box(folder, cage, 0, 0, -4, 8, 9, 0.4, bars)
	box(folder, cage, 0, 9, 0, 8, 0.4, 8, bars)
	Facility.CellDoor = box(folder, cage, 0, 0, 4, 8, 9, 0.4, bars)
	Facility.CellSpawn = cage * CFrame.new(0, 4, 0) * CFrame.Angles(0, math.pi, 0)
	Facility.CellOut = cage * CFrame.new(0, 4, 8) * CFrame.Angles(0, math.pi, 0)
	Facility.Prompts.Cell = Build.prompt(Facility.CellDoor, "Force the lock", "Cell door", 5)

	folder.Parent = workspace

	-- What blocks sight and movement: the building, not people or items.
	local solid = RaycastParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = { folder, workspace.Atrium, workspace.Arena }
	solid.RespectCanCollide = true
	Facility.Solid = solid
end

-- The wings open once the players have met.
function Facility.setOpen(open)
	for _, part in ipairs(World.WingDoors) do
		part.CanCollide = not open
		part.Transparency = open and 1 or 0
		part:FindFirstChildOfClass("SurfaceGui").Enabled = not open
	end
end

return Facility
