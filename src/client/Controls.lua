-- Flashlight and intro skipping, by keyboard, gamepad or touch button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)

local Controls = {}

local player = Players.LocalPlayer

function Controls.start(gui, voteSkip)
	local state = ReplicatedStorage:WaitForChild("GameState")
	local torch = Ui.new("Part", {
		Name = "Flashlight",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(0.2, 0.2, 0.2),
	}, workspace)
	local beam = Ui.new("SpotLight", {
		Angle = 55,
		Brightness = 3,
		Range = 50,
		Color = Color3.fromRGB(255, 244, 220),
		Shadows = true,
		Enabled = false,
	}, torch)
	RunService:BindToRenderStep("Flashlight", Enum.RenderPriority.Camera.Value + 2, function()
		torch.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0.6, -0.5, 0)
	end)

	local function button(text, position)
		return Ui.new("TextButton", {
			AnchorPoint = Vector2.new(1, 0),
			Position = position,
			Size = UDim2.fromOffset(130, 44),
			BackgroundColor3 = Ui.Ink,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			TextColor3 = Ui.Paper,
			Font = Enum.Font.SpecialElite,
			TextSize = 17,
			Text = text,
			ZIndex = 7,
		}, gui)
	end
	local light = button("Light [F]", UDim2.new(1, -20, 0.36, 0))
	local skip = button("Skip [K]", UDim2.new(1, -20, 0, 12))

	local voted = false
	local function toggle()
		beam.Enabled = not beam.Enabled
	end
	local function vote()
		if skip.Visible and not voted then
			voted = true
			skip.Text = "Skip: voted"
			voteSkip()
		end
	end

	light.Activated:Connect(toggle)
	skip.Activated:Connect(vote)
	UserInputService.InputBegan:Connect(function(input, handled)
		if handled then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.DPadUp then
			toggle()
		elseif input.KeyCode == Enum.KeyCode.K or input.KeyCode == Enum.KeyCode.DPadDown then
			vote()
		end
	end)

	local function phaseChanged()
		local phase = state:GetAttribute("Phase")
		local intro = phase == "CIRCUS" or phase == "VAN"
		skip.Visible = intro
		light.Visible = not intro
		if intro then
			beam.Enabled = false
		elseif phase == "ROOMS" and player.Character then
			beam.Enabled = true
		end
	end
	state:GetAttributeChangedSignal("Phase"):Connect(phaseChanged)
	phaseChanged()
end

return Controls
