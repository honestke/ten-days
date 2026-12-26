-- Plays the named sounds from Config, flat or at a place in the world.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Audio = {}

local loops = {}

local function make(name, parent, volume)
	local spec = Config.Sounds[name]
	local sound = Instance.new("Sound")
	sound.SoundId = string.find(spec[1], "rbxassetid") and spec[1] or "rbxasset://sounds/" .. spec[1]
	sound.PlaybackSpeed = spec[2]
	sound.Volume = spec[3] * (volume or 1)
	sound.Parent = parent
	return sound
end

function Audio.play(name, volume)
	local sound = make(name, SoundService, volume)
	sound:Play()
	Debris:AddItem(sound, 8)
end

function Audio.at(name, position, volume)
	local spot = Instance.new("Part")
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanQuery = false
	spot.Transparency = 1
	spot.Size = Vector3.new(0.2, 0.2, 0.2)
	spot.CFrame = CFrame.new(position)
	spot.Parent = workspace
	local sound = make(name, spot, volume)
	sound.RollOffMaxDistance = 120
	sound:Play()
	Debris:AddItem(spot, 8)
end

-- Fades a loop up or down. 0 is silence.
function Audio.loop(name, level)
	local loop = loops[name]
	if not loop then
		if level == 0 then
			return
		end
		loop = { sound = make(name, SoundService, 0), level = 0 }
		loop.sound.Looped = true
		loop.sound:Play()
		loops[name] = loop
	end
	if loop.level ~= level then
		loop.level = level
		TweenService:Create(loop.sound, TweenInfo.new(1.5), { Volume = Config.Sounds[name][3] * level }):Play()
	end
end

return Audio
