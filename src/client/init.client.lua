local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui = Instance.new("ScreenGui")
gui.Name = "TenDays"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

-- Resetting is not a way out of dying, so the button is off. It can take a few
-- tries before Roblox accepts this.
task.spawn(function()
	for _ = 1, 10 do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) then
			break
		end
		task.wait(1)
	end
end)

local function act(name, value)
	remotes.Act:FireServer(name, value)
end

require(script.Hud).start(gui)
require(script.Creatures).start()
require(script.Senses).start(gui)
local handlers = require(script.Effects).start(gui)
handlers.Input = require(script.InputPanel).start(gui, function(text)
	remotes.Submit:FireServer(text)
end)
local panels = require(script.Panels)
for name, handler in pairs(panels.start(gui, act)) do
	handlers[name] = handler
end
require(script.Controls).start(gui, act, panels.toggleBag, function()
	remotes.Skip:FireServer()
end)

remotes.Fx.OnClientEvent:Connect(function(fx)
	local handler = handlers[fx.kind]
	if handler then
		handler(fx)
	end
end)
remotes.Ready:FireServer()
