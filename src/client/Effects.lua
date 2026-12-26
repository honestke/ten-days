-- Everything the server asks the screen to do: speech, fades, gas and shaking.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)

local Effects = {}

local function tween(object, seconds, goal)
	TweenService:Create(object, TweenInfo.new(seconds), goal):Play()
end

function Effects.start(gui)
	local blur = Ui.new("BlurEffect", { Size = 0 }, Lighting)
	local tint = Ui.new("ColorCorrectionEffect", {}, Lighting)
	local shaking = false

	local cover = Ui.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, gui)
	local speaker = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.82, -34),
		Size = UDim2.new(0.7, 0, 0, 24),
		TextColor3 = Ui.Blood,
		TextSize = 18,
		ZIndex = 6,
	})
	local speech = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.82, -30),
		Size = UDim2.new(0.7, 0, 0, 60),
		TextSize = 24,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	local notice = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.new(0.6, 0, 0, 40),
		TextSize = 24,
		ZIndex = 6,
	})
	local title = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.new(0.9, 0, 0, 90),
		TextSize = 72,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		ZIndex = 6,
	})

	local sounds = {}
	for name, id in pairs(Config.Sounds) do
		sounds[name] = Ui.new("Sound", { SoundId = id, Volume = 0.4 }, SoundService)
	end

	RunService:BindToRenderStep("VanShake", Enum.RenderPriority.Camera.Value + 1, function()
		if shaking then
			local t = os.clock()
			local camera = workspace.CurrentCamera
			camera.CFrame = camera.CFrame
				* CFrame.new(math.noise(t * 5, 0) * 0.25, math.noise(0, t * 7) * 0.35, 0)
				* CFrame.Angles(0, 0, math.noise(t * 3, 5) * 0.05)
		end
	end)

	-- Each new line cancels the clean-up of the one before it.
	local speechId, noticeId = 0, 0
	local on = {}

	function on.Dialogue(fx)
		speechId = speechId + 1
		local id = speechId
		speaker.Text = fx.speaker
		speech.Text = fx.text
		speech.MaxVisibleGraphemes = 0
		local length = utf8.len(fx.text) or #fx.text
		tween(speech, math.min(fx.time * 0.5, length * 0.035), { MaxVisibleGraphemes = length })
		task.delay(fx.time, function()
			if speechId == id then
				speaker.Text = ""
				speech.Text = ""
			end
		end)
	end

	function on.Notice(fx)
		noticeId = noticeId + 1
		local id = noticeId
		notice.Text = fx.text
		notice.TextColor3 = fx.good and Ui.Good or Ui.Paper
		sounds[fx.good and "Good" or "Bad"]:Play()
		task.delay(2.5, function()
			if noticeId == id then
				notice.Text = ""
			end
		end)
	end

	function on.Title(fx)
		title.Text = fx.text
		tween(title, 0.8, { TextTransparency = 0 })
		task.delay(3, function()
			tween(title, 1.5, { TextTransparency = 1 })
		end)
	end

	function on.Fade(fx)
		tween(cover, fx.time, { BackgroundTransparency = fx.dark and 0 or 1 })
	end

	function on.Look(fx)
		local camera = workspace.CurrentCamera
		camera.CFrame = fx.cf.Rotation + camera.CFrame.Position
	end

	function on.Effect(fx)
		if fx.name == "shake" then
			shaking = fx.on
		elseif fx.name == "gas" then
			tween(blur, fx.on and 9 or 6, { Size = fx.on and 28 or 0 })
			tween(tint, fx.on and 9 or 6, {
				Saturation = fx.on and -0.7 or 0,
				TintColor = fx.on and Color3.fromRGB(206, 226, 200) or Color3.new(1, 1, 1),
			})
		end
	end

	return on
end

return Effects
