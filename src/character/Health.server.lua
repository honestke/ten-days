-- Replaces the healing Roblox gives every character. In the holding rooms you
-- heal slowly. During the ten days, food and medicine are the only cure.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local humanoid = script.Parent:WaitForChild("Humanoid")
local state = ReplicatedStorage:WaitForChild("GameState")

while humanoid.Parent and humanoid.Health > 0 do
	task.wait(1)
	local phase = state:GetAttribute("Phase")
	if phase ~= "SURVIVE" and phase ~= "BOSS" and humanoid.Health > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + 1)
	end
end
