-- Keyboard, gamepad and touch controls, the flashlight and spectating.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"))
local Ui = require(script.Parent.Ui)

local Controls = {}

local player = Players.LocalPlayer
local Key = Enum.KeyCode

function Controls.start(gui, act, toggleBag, voteSkip)
	local state = ReplicatedStorage:WaitForChild("GameState")

	local function living()
		local phase = state:GetAttribute("Phase")
		return phase == "SURVIVE" or phase == "BOSS"
	end

	-- The flashlight ---------------------------------------------------------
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
	local crouching = false
	RunService:BindToRenderStep("Flashlight", Enum.RenderPriority.Camera.Value + 2, function()
		local camera = workspace.CurrentCamera
		if living() then
			local charge = player:GetAttribute("Torch") or 100
			-- A dying battery stutters.
			beam.Enabled = player:GetAttribute("LightOn") == true and not (charge < 15 and math.noise(os.clock() * 9, 0) > 0.15)
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.CameraOffset = Vector3.new(0, crouching and living() and -1.6 or 0, 0)
		end
		if player:GetAttribute("Dead") and living() then
			-- Watch whoever is still standing.
			for _, other in ipairs(Players:GetPlayers()) do
				local body = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
				if other ~= player and body and not other:GetAttribute("Dead") then
					camera.CameraSubject = body
					break
				end
			end
		elseif humanoid and camera.CameraSubject ~= humanoid then
			camera.CameraSubject = humanoid
		end
		torch.CFrame = camera.CFrame * CFrame.new(0.6, -0.5, 0)
	end)
	player:GetAttributeChangedSignal("Light"):Connect(function()
		for _, light in ipairs(Items.Lights) do
			if light.id == player:GetAttribute("Light") then
				beam.Color = light.colour
			end
		end
	end)

	-- What each control does ---------------------------------------------------
	local sprinting = false
	local voted = false
	local skip
	local commands = {}
	function commands.Light()
		if living() then
			act("light", not player:GetAttribute("LightOn"))
		else
			beam.Enabled = not beam.Enabled
		end
	end
	function commands.Sprint(down)
		sprinting = down
		act("sprint", sprinting)
	end
	function commands.Crouch()
		crouching = not crouching
		act("crouch", crouching)
	end
	function commands.Strike()
		act("strike")
	end
	function commands.First()
		act("ability", 1)
	end
	function commands.Second()
		act("ability", 2)
	end
	function commands.Adrenaline()
		act("adrenaline")
	end
	function commands.Bag()
		if living() then
			toggleBag()
		end
	end
	function commands.Skip()
		if skip.Visible and not voted then
			voted = true
			skip.Text = "Skip: voted"
			voteSkip()
		end
	end

	local BINDS = {
		[Key.F] = "Light", [Key.DPadUp] = "Light",
		[Key.LeftShift] = "Sprint", [Key.ButtonL3] = "Sprint",
		[Key.C] = "Crouch", [Key.ButtonB] = "Crouch",
		[Key.ButtonR2] = "Strike",
		[Key.One] = "First", [Key.ButtonL1] = "First",
		[Key.Two] = "Second", [Key.ButtonR1] = "Second",
		[Key.Q] = "Adrenaline", [Key.ButtonY] = "Adrenaline",
		[Key.B] = "Bag", [Key.DPadRight] = "Bag",
		[Key.K] = "Skip", [Key.DPadDown] = "Skip",
	}
	UserInputService.InputBegan:Connect(function(input, handled)
		if handled then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			commands.Strike()
		elseif BINDS[input.KeyCode] then
			commands[BINDS[input.KeyCode]](true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if BINDS[input.KeyCode] == "Sprint" then
			commands.Sprint(false)
		end
	end)
	-- Jumping also climbs out of a locker and breaks the masked man's grip.
	UserInputService.JumpRequest:Connect(function()
		if player:GetAttribute("Hidden") then
			act("leave")
		elseif player:GetAttribute("Held") then
			act("struggle")
		end
	end)

	-- On-screen buttons. Touch players get all of them ---------------------------
	local touch = UserInputService.TouchEnabled
	local function button(text, position, action)
		local b = Ui.new("TextButton", {
			AnchorPoint = Vector2.new(1, 0),
			Position = position,
			Size = UDim2.fromOffset(touch and 84 or 130, touch and 38 or 34),
			BackgroundColor3 = Ui.Ink,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			TextColor3 = Ui.Paper,
			Font = Enum.Font.SpecialElite,
			TextSize = 15,
			Text = text,
			ZIndex = 7,
		}, gui)
		b.Activated:Connect(action)
		return b
	end
	skip = button("Skip [K]", UDim2.new(1, -20, 0, 12), commands.Skip)
	local light = button(touch and "Light" or "Light [F]", UDim2.new(1, -20, 0.4, 0), commands.Light)
	local later = { button(touch and "Bag" or "Bag [B]", UDim2.new(1, -20, 0.4, 42), commands.Bag) }
	if touch then
		local extra = {
			{ "Strike", commands.Strike },
			{ "Run", function()
				commands.Sprint(not sprinting)
			end },
			{ "Crouch", commands.Crouch },
			{ "Power 1", commands.First },
			{ "Power 2", commands.Second },
			{ "Adrenaline", commands.Adrenaline },
		}
		for i, spec in ipairs(extra) do
			local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
			table.insert(later, button(spec[1], UDim2.new(1, -110 - column * 90, 0.4, row * 42), spec[2]))
		end
	else
		table.insert(later, Ui.label(gui, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -20, 1, -16),
			Size = UDim2.fromOffset(150, 84),
			TextSize = 14,
			TextColor3 = Ui.Dim,
			TextStrokeTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			Text = "Click  strike\nShift  run\nC  crouch\nQ  adrenaline",
		}))
	end

	local function phaseChanged()
		local phase = state:GetAttribute("Phase")
		local intro = phase == "CIRCUS" or phase == "VAN"
		skip.Visible = intro
		light.Visible = not intro and phase ~= "END"
		for _, object in ipairs(later) do
			object.Visible = living()
		end
		if intro then
			beam.Enabled = false
		elseif phase == "ROOMS" and player.Character then
			beam.Enabled = true
		elseif phase == "PARK" then
			voted = false
			skip.Text = "Skip [K]"
			beam.Enabled = false
			crouching = false
		end
	end
	state:GetAttributeChangedSignal("Phase"):Connect(phaseChanged)
	phaseChanged()
end

return Controls
