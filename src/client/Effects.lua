-- Everything the server asks the screen to do: speech, fades, gas and shaking.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent.Audio)
local Hud = require(script.Parent.Hud)
local Panels = require(script.Parent.Panels)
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
		Position = UDim2.new(0.5, 0, 0.7, -34),
		Size = UDim2.new(0.7, 0, 0, 24),
		TextColor3 = Ui.Blood,
		TextSize = 18,
		ZIndex = 6,
	})
	local speech = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.7, -30),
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

	local shakeUntil, shakePower = 0, 0

	RunService:BindToRenderStep("VanShake", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock()
		if t < shakeUntil then
			local camera = workspace.CurrentCamera
			local power = shakePower * math.min(1, (shakeUntil - t) * 2)
			camera.CFrame = camera.CFrame * CFrame.new(math.noise(t * 20, 0) * power, math.noise(0, t * 20) * power, 0)
		end
		if shaking then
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
		Audio.play(fx.good and "Good" or "Bad")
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

	local function shake(seconds, power)
		shakeUntil, shakePower = os.clock() + seconds, power
	end

	-- A flash of colour over everything, for blows and abilities.
	local flash = Ui.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, gui)
	local function flashColour(colour, strength, seconds)
		flash.BackgroundColor3 = colour
		flash.BackgroundTransparency = 1 - strength
		tween(flash, seconds, { BackgroundTransparency = 1 })
	end

	local function disc(at, radius, colour, transparency)
		local part = Ui.new("Part", {
			Shape = Enum.PartType.Cylinder,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Color = colour,
			Transparency = transparency,
			Size = Vector3.new(0.2, radius * 2, radius * 2),
			CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
		}, workspace)
		return part
	end

	local function near(at)
		return (workspace.CurrentCamera.CFrame.Position - at).Magnitude
	end

	function on.Hurt()
		flashColour(Color3.fromRGB(170, 20, 20), 0.45, 0.5)
		shake(0.35, 0.5)
		Audio.play("Hurt")
	end

	function on.Pulse(fx)
		flashColour(fx.colour, 0.35, 0.9)
	end

	function on.Ability(fx)
		flashColour(fx.colour, 0.3, 0.8)
		Hud.abilityUsed(fx.slot, fx.time, fx.cooldown)
		Audio.play("Good", 1.2)
	end

	function on.Swing()
		shake(0.15, 0.15)
		Audio.play("Step", 0.8)
	end

	function on.Impact(fx)
		Audio.at("Hit", fx.at)
	end

	function on.Growl(fx)
		local root = fx.model and fx.model:FindFirstChild("HumanoidRootPart")
		if root then
			Audio.at(fx.scream and "Scream" or "Growl", root.Position)
		end
		if fx.scream then
			shake(1, 0.4)
		end
	end

	function on.Decoy(fx)
		for _ = 1, 4 do
			Audio.at("Alarm", fx.at)
			task.wait(2)
		end
	end

	function on.Turning(fx)
		Audio.at("Transform", fx.at)
		Audio.at("Scream", fx.at, 0.8)
		if near(fx.at) < 60 then
			shake(1.5, 0.5)
		end
	end

	-- A warning on the ground that fills up as the blow gets closer.
	function on.Ring(fx)
		local edge = disc(fx.at, fx.radius, Color3.fromRGB(255, 70, 50), 0.75)
		local fill = disc(fx.at + Vector3.new(0, 0.1, 0), 0.5, Color3.fromRGB(255, 40, 30), 0.5)
		tween(fill, fx.time, { Size = Vector3.new(0.2, fx.radius * 2, fx.radius * 2) })
		Debris:AddItem(edge, fx.time + 0.1)
		Debris:AddItem(fill, fx.time + 0.1)
	end

	function on.Blast(fx)
		local wave = disc(Vector3.new(fx.at.X, 0.4, fx.at.Z), 2, Color3.fromRGB(255, 190, 120), 0.3)
		tween(wave, 0.5, { Size = Vector3.new(0.2, fx.radius * 2.4, fx.radius * 2.4), Transparency = 1 })
		Debris:AddItem(wave, 0.6)
		Audio.at("Slam", fx.at)
		shake(0.7, math.clamp(60 / math.max(10, near(fx.at)), 0.2, 1.6))
	end

	function on.Shot(fx)
		local gap = fx.to - fx.from
		local beam = Ui.new("Part", {
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 230, 150),
			Size = Vector3.new(0.12, 0.12, gap.Magnitude),
			CFrame = CFrame.lookAt(fx.from, fx.to) * CFrame.new(0, 0, -gap.Magnitude / 2),
		}, workspace)
		tween(beam, 0.2, { Transparency = 1 })
		Debris:AddItem(beam, 0.25)
		Audio.at("Hit", fx.from, 0.8)
	end

	function on.Transform(fx)
		Audio.at("Transform", fx.at, 1.4)
		shake(5, 0.9)
		tween(tint, 2, { Saturation = -1, Contrast = 0.4 })
		task.delay(5, function()
			tween(tint, 2, { Saturation = 0, Contrast = 0 })
		end)
		for i = 1, 10 do
			local wave = disc(Vector3.new(fx.at.X, 0.3 + i * 0.7, fx.at.Z), 2, Color3.fromRGB(160, 20, 24), 0.4)
			tween(wave, 0.8, { Size = Vector3.new(0.2, 24, 24), Transparency = 1 })
			Debris:AddItem(wave, 1)
			task.wait(0.45)
		end
	end

	function on.Bag(fx)
		Hud.setAbilities(fx.abilities)
		Panels.setBag(fx)
	end

	on.Profile = Panels.setProfile

	return on
end

return Effects
