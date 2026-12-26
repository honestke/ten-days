-- Builds walking characters for creatures, staff, the detective and the boss.
-- The client animates anything tagged "Creature".
local CollectionService = game:GetService("CollectionService")

local Rig = {}

local rgb = Color3.fromRGB

Rig.Looks = {
	Zombie = { skin = rgb(110, 130, 96), coat = rgb(84, 88, 80), eyes = rgb(230, 220, 120) },
	Brute = { skin = rgb(130, 84, 78), coat = rgb(60, 44, 42), eyes = rgb(255, 90, 60) },
	Stalker = { skin = rgb(200, 196, 188), coat = rgb(188, 184, 176) },
	Screamer = { skin = rgb(150, 150, 170), coat = rgb(110, 104, 130), eyes = rgb(255, 255, 255) },
	Turned = { skin = rgb(110, 130, 96), coat = rgb(90, 90, 100), eyes = rgb(255, 40, 40) },
	Guard = { skin = rgb(190, 150, 120), coat = rgb(30, 34, 44), hat = rgb(20, 22, 28), eyes = rgb(24, 18, 16) },
	Scientist = { skin = rgb(200, 160, 130), coat = rgb(226, 228, 226), eyes = rgb(24, 18, 16) },
	Masked = { skin = rgb(240, 238, 230), coat = rgb(70, 10, 18), eyes = rgb(0, 0, 0), hat = rgb(12, 12, 14) },
	Unmasked = { skin = rgb(168, 120, 112), coat = rgb(70, 10, 18), eyes = rgb(255, 160, 60) },
	Monster = { skin = rgb(120, 60, 58), coat = rgb(90, 30, 34), eyes = rgb(255, 60, 30) },
	Detective = { skin = rgb(176, 134, 104), coat = rgb(110, 92, 66), hat = rgb(70, 58, 42), eyes = rgb(24, 18, 16) },
	Soldier = { skin = rgb(180, 140, 110), coat = rgb(70, 84, 56), hat = rgb(60, 72, 48), eyes = rgb(24, 18, 16) },
}

local function limb(model, name, size, colour, collide)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = colour
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = collide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function joint(name, a, b, c0, c1)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = a
	motor.Part1 = b
	motor.C0 = c0
	motor.C1 = c1
	b.CFrame = a.CFrame * c0
	motor.Parent = a
	return motor
end

local function stick(model, to, size, offset, colour, material)
	local part = limb(model, "Detail", size, colour, false)
	part.Material = material or Enum.Material.SmoothPlastic
	part.Massless = true
	joint("Detail", to, part, offset, CFrame.new())
	return part
end

-- Rounds off a body part. Kept to bodies without a player's clothes, which
-- only show on plain blocks.
local function round(part, class, scale)
	local mesh = Instance.new(class)
	mesh.Scale = scale or Vector3.new(1, 1, 1)
	if class == "SpecialMesh" then
		mesh.MeshType = Enum.MeshType.Sphere
	end
	mesh.Parent = part
end

-- `dress` is a player's character whose clothes the new body should wear.
function Rig.new(kind, cf, scale, dress)
	local look = Rig.Looks[kind]
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = kind
	local function v(x, y, z)
		return Vector3.new(x * s, y * s, z * s)
	end
	local function at(x, y, z)
		return CFrame.new(x * s, y * s, z * s)
	end

	local root = limb(model, "HumanoidRootPart", v(2, 2, 1), look.coat, false)
	root.Transparency = 1
	root.CFrame = cf
	local torso = limb(model, "Torso", v(2, 2, 1), look.coat, true)
	local head = limb(model, "Head", v(1.2, 1.2, 1.2), look.skin, true)
	local rightArm = limb(model, "Right Arm", v(1, 2, 1), look.coat, false)
	local leftArm = limb(model, "Left Arm", v(1, 2, 1), look.coat, false)
	local rightLeg = limb(model, "Right Leg", v(1, 2, 1), rgb(26, 26, 30), false)
	local leftLeg = limb(model, "Left Leg", v(1, 2, 1), rgb(26, 26, 30), false)

	joint("RootJoint", root, torso, CFrame.new(), CFrame.new())
	joint("Neck", torso, head, at(0, 1.6, 0), CFrame.new())
	-- Limbs hang from their joint, which sits at the shoulder or hip.
	local function hang(name, part, x, y)
		local motor = joint(name, torso, part, at(x, y, 0), at(0, 0.8, 0))
		part.CFrame = torso.CFrame * at(x, y - 0.8, 0)
		return motor
	end
	hang("Right Shoulder", rightArm, 1.5, 0.8)
	hang("Left Shoulder", leftArm, -1.5, 0.8)
	hang("Right Hip", rightLeg, 0.5, -1.2)
	hang("Left Hip", leftLeg, -0.5, -1.2)

	round(head, "SpecialMesh")
	if not dress then
		for _, part in ipairs({ torso, rightArm, leftArm, rightLeg, leftLeg }) do
			part.Material = Enum.Material.Fabric
		end
		-- Slimmer than the blocks underneath, which still do the bumping.
		round(torso, "SpecialMesh", Vector3.new(0.88, 1.35, 1))
		for _, part in ipairs({ rightArm, leftArm }) do
			round(part, "CylinderMesh", Vector3.new(0.6, 1, 0.6))
		end
		for _, part in ipairs({ rightLeg, leftLeg }) do
			round(part, "CylinderMesh", Vector3.new(0.78, 1, 0.78))
		end
		local function lump(to, size, offset, colour, material)
			round(stick(model, to, size, offset, colour, material), "SpecialMesh")
		end
		local cloth = Enum.Material.Fabric
		lump(torso, v(2.1, 1.7, 1.1), at(0, 0.35, 0), look.coat, cloth)
		lump(torso, v(1.7, 1.3, 0.98), at(0, -0.65, 0), look.coat, cloth)
		lump(torso, v(0.55, 0.9, 0.55), at(0, 1.1, 0), look.skin)
		for _, arm in ipairs({ rightArm, leftArm }) do
			lump(arm, v(0.85, 0.9, 0.85), at(-0.1 * (arm == rightArm and 1 or -1), 0.8, 0), look.coat, cloth)
			lump(arm, v(0.5, 0.75, 0.6), at(0, -1.2, -0.05), look.skin)
		end
		for _, leg in ipairs({ rightLeg, leftLeg }) do
			lump(leg, v(0.85, 0.5, 1.45), at(0, -0.85, -0.25), rgb(20, 20, 22), Enum.Material.Leather)
		end
	end

	if look.eyes then
		for _, x in ipairs({ -0.28, 0.28 }) do
			local eye = stick(model, head, v(0.26, 0.22, 0.2), at(x, 0.08, -0.48), look.eyes, Enum.Material.Neon)
			round(eye, "SpecialMesh")
		end
	end
	if look.hat then
		round(stick(model, head, v(1.8, 0.12, 1.8), at(0, 0.42, 0), look.hat, Enum.Material.Fabric), "CylinderMesh")
		round(stick(model, head, v(1.15, 0.8, 1.15), at(0, 0.82, 0), look.hat, Enum.Material.Fabric), "CylinderMesh")
	end
	if dress then
		for _, class in ipairs({ "Shirt", "Pants" }) do
			local clothing = dress:FindFirstChildOfClass(class)
			if clothing then
				clothing:Clone().Parent = model
			end
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.HipHeight = 2 * s - 2
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("Kind", kind)
	return model, root, humanoid
end

-- Puts a finished rig into the world, driven by the server.
function Rig.place(model)
	model.Parent = workspace
	CollectionService:AddTag(model, "Creature")
	local root = model.PrimaryPart
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
end

return Rig
