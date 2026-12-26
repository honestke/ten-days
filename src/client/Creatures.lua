-- Brings every creature to life: walking, reaching, swinging and falling.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent.Audio)

local Creatures = {}

local tracked = {}

local function add(model)
	-- Parts can arrive a moment after the model does.
	local torso = model:WaitForChild("Torso", 10)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not torso or not root then
		return
	end
	local joints = {}
	for _, name in ipairs({ "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip", "Neck" }) do
		local motor = torso:WaitForChild(name, 10)
		if not motor then
			return
		end
		joints[name] = { motor = motor, rest = motor.C0 }
	end
	tracked[model] = { root = root, joints = joints, phase = 0, stepAt = 0, kind = model:GetAttribute("Kind") }
end

local REACHES = { Zombie = 1.3, Turned = 1.3, Brute = 0.7, Monster = 0.6, Screamer = 0.4, Stalker = 0.9 }

local function animate(model, rig, dt)
	local v = rig.root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local size = rig.root.Size.Y / 2
	rig.phase = rig.phase + dt * math.min(speed, 30) * 0.55 / size
	local swing = math.sin(rig.phase) * math.min(1, speed / 10) * 0.8
	local reach = REACHES[rig.kind] or 0
	local strike = math.max(0, 1 - (os.clock() - (rig.swungAt or -9)) * 2.5)
	local dead = model:GetAttribute("Dead")

	local function pose(name, angle, roll)
		local joint = rig.joints[name]
		joint.motor.C0 = joint.rest * CFrame.Angles(angle, 0, roll or 0)
	end
	if dead then
		pose("Right Shoulder", 2.6)
		pose("Left Shoulder", 2.4)
		return
	end
	pose("Right Hip", swing)
	pose("Left Hip", -swing)
	pose("Right Shoulder", reach - swing * 0.6 + strike * 1.6)
	pose("Left Shoulder", reach + swing * 0.6 + strike * 1.2)
	pose("Neck", 0, reach > 0 and math.sin(os.clock() * 1.7 + size) * 0.25 or 0)

	local step = math.floor(rig.phase / math.pi)
	if step ~= rig.stepAt and speed > 2 then
		rig.stepAt = step
		local camera = workspace.CurrentCamera.CFrame.Position
		if (camera - rig.root.Position).Magnitude < 70 then
			Audio.at(size > 2 and "Slam" or "Step", rig.root.Position, size > 2 and 0.5 or 0.9)
		end
	end
end

function Creatures.models()
	return tracked
end

function Creatures.start()
	CollectionService:GetInstanceAddedSignal("Creature"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Creature"):Connect(function(model)
		tracked[model] = nil
	end)
	for _, model in ipairs(CollectionService:GetTagged("Creature")) do
		task.spawn(add, model)
	end
	RunService.RenderStepped:Connect(function(dt)
		for model, rig in pairs(tracked) do
			local swung = model:GetAttribute("Swing")
			if swung ~= rig.swing then
				rig.swing = swung
				rig.swungAt = os.clock()
			end
			animate(model, rig, dt)
		end
	end)
end

return Creatures
