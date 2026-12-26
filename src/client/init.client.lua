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

require(script.Hud).start(gui)
local handlers = require(script.Effects).start(gui)
handlers.Input = require(script.InputPanel).start(gui, function(text)
	remotes.Submit:FireServer(text)
end)
require(script.Controls).start(gui, function()
	remotes.Skip:FireServer()
end)

remotes.Fx.OnClientEvent:Connect(function(fx)
	local handler = handlers[fx.kind]
	if handler then
		handler(fx)
	end
end)
remotes.Ready:FireServer()
