-- What the player's own body does to their view: poison, wounds, fear, and
-- the hallucinations that come with staying awake too long.
--
-- A phantom can be told from the real thing. It makes no footsteps, casts no
-- shadow, its eyes do not glow, and it is gone when you get close.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent.Audio)
local Creatures = require(script.Parent.Creatures)
local Ui = require(script.Parent.Ui)

local Senses = {}

local player = Players.LocalPlayer
local WHISPERS = { "behind you", "they left you here", "don't sleep", "the show is starting", "he knows your name", "count the days", "open the door" }

local phantom

local function clearPhantom()
	if phantom then
		phantom:Destroy()
		phantom = nil
	end
end

local function makePhantom()
	local source
	for model in pairs(Creatures.models()) do
		if not model:GetAttribute("Dead") and model:GetAttribute("Kind") ~= "Monster" then
			source = model
			break
		end
	end
	if not source then
		return
	end
	clearPhantom()
	local copy = source:Clone()
	for _, part in ipairs(copy:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CastShadow = false
			if part.Material == Enum.Material.Neon then
				part.Material = Enum.Material.SmoothPlastic
				part.Color = Color3.new(0, 0, 0)
			end
		elseif part:IsA("Humanoid") then
			part:Destroy()
		end
	end
	local camera = workspace.CurrentCamera.CFrame
	local angle = (math.random() - 0.5) * 1.2
	local direction = (camera * CFrame.Angles(0, angle, 0)).LookVector
	local at = camera.Position + Vector3.new(direction.X, 0, direction.Z).Unit * math.random(20, 32)
	copy:PivotTo(CFrame.lookAt(at, Vector3.new(camera.Position.X, at.Y, camera.Position.Z)))
	copy.Name = "Phantom"
	copy.Parent = workspace
	phantom = copy
	task.delay(2 + math.random() * 3, function()
		if phantom == copy then
			clearPhantom()
		end
	end)
end

function Senses.start(gui)
	local state = ReplicatedStorage:WaitForChild("GameState")
	local blur = Ui.new("BlurEffect", { Size = 0 }, Lighting)
	local tint = Ui.new("ColorCorrectionEffect", {}, Lighting)
	local whisper = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(320, 30),
		TextSize = 18,
		TextTransparency = 0.45,
	})

	local function hallucinate(dread)
		local roll = math.random()
		local camera = workspace.CurrentCamera.CFrame
		if roll < 0.35 then
			makePhantom()
		elseif roll < 0.6 then
			-- Footsteps from behind, where nobody is.
			for _ = 1, 4 do
				Audio.at("Step", (camera * CFrame.new(math.random(-3, 3), -2, 9)).Position, 0.9)
				task.wait(0.42)
			end
		elseif roll < 0.75 then
			Audio.at("Growl", (camera * CFrame.new(math.random(-20, 20), 0, 14)).Position, 0.5)
		else
			whisper.Text = WHISPERS[math.random(#WHISPERS)]
			whisper.Position = UDim2.fromScale(0.25 + math.random() * 0.5, 0.25 + math.random() * 0.4)
			task.wait(1 + dread)
			whisper.Text = ""
		end
	end

	task.spawn(function()
		while true do
			local dread = player:GetAttribute("Dread") or 0
			task.wait(4 + 16 * (1 - dread) * (0.5 + math.random()))
			if dread > 0 and not player:GetAttribute("Dead") then
				hallucinate(dread)
			end
		end
	end)

	-- The heartbeat quickens with fear.
	task.spawn(function()
		while true do
			local stress = player:GetAttribute("Stress") or 0
			if stress > 45 and not player:GetAttribute("Dead") then
				Audio.play("Heart", stress / 100)
				task.wait(1.3 - stress / 125)
			else
				task.wait(0.5)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dread = player:GetAttribute("Dread") or 0
		local sick = player:GetAttribute("Sick")
		local turned = player:GetAttribute("Turned")
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local hurt = humanoid and math.max(0, 1 - humanoid.Health / 45) or 0
		blur.Size = (sick and 7 + math.sin(now * 1.5) * 5 or 0) + dread * (3 + math.sin(now * 0.8) * 3)
		tint.Saturation = -0.5 * hurt - 0.35 * dread
		tint.Contrast = 0.25 * dread
		if turned then
			tint.TintColor = Color3.fromRGB(255, 120, 110)
		elseif player:GetAttribute("Adrenaline") then
			tint.TintColor = Color3.fromRGB(255, 200, 180)
		elseif sick then
			tint.TintColor = Color3.fromRGB(214, 245, 196)
		else
			tint.TintColor = Color3.fromRGB(255, 255 - math.floor(70 * hurt), 255 - math.floor(70 * hurt))
		end
		if phantom then
			local at = phantom:GetPivot().Position
			if (workspace.CurrentCamera.CFrame.Position - at).Magnitude < 11 then
				clearPhantom()
			end
		end

		local phase = state:GetAttribute("Phase")
		local boss = state:GetAttribute("BossName") ~= ""
		-- Silence is part of it: the ambience drops away during a chase.
		local chased = player:GetAttribute("Chased") and not boss
		Audio.loop("Chase", chased and 1 or 0)
		Audio.loop("Boss", boss and 1 or 0)
		Audio.loop("Ambience", (chased or boss or phase == "PARK") and 0 or 1)
	end)

	-- Alarms pulse for as long as they last.
	task.spawn(function()
		while true do
			if state:GetAttribute("Alarm") then
				Audio.play("Alarm", 0.6)
			end
			task.wait(1.1)
		end
	end)
end

return Senses
