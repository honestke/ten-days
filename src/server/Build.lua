-- Small helpers for building the world out of parts.
local Build = {}

function Build.part(parent, props)
	local part = Instance.new(props.ClassName or "Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.Concrete
	for key, value in pairs(props) do
		if key ~= "ClassName" then
			part[key] = value
		end
	end
	part.Parent = parent
	return part
end

-- A box placed inside `frame`. x and z are its centre, y is its underside.
function Build.box(parent, frame, x, y, z, w, h, d, props)
	local all = {
		Size = Vector3.new(w, h, d),
		CFrame = frame * CFrame.new(x, y + h / 2, z),
	}
	for key, value in pairs(props or {}) do
		all[key] = value
	end
	return Build.part(parent, all)
end

-- A wall across the x axis with a doorway in the middle.
function Build.doorway(parent, frame, z, wallWidth, wallHeight, doorWidth, doorHeight, props)
	local side = (wallWidth - doorWidth) / 2
	local offset = (doorWidth + side) / 2
	Build.box(parent, frame, -offset, 0, z, side, wallHeight, 1, props)
	Build.box(parent, frame, offset, 0, z, side, wallHeight, 1, props)
	if wallHeight > doorHeight then
		Build.box(parent, frame, 0, doorHeight, z, doorWidth, wallHeight - doorHeight, 1, props)
	end
end

function Build.text(part, face, text, colour, background)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.2
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = background or Color3.fromRGB(18, 20, 22)
	label.BackgroundTransparency = background and 0 or 0.25
	label.TextColor3 = colour or Color3.fromRGB(230, 230, 220)
	label.Font = Enum.Font.SpecialElite
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

function Build.light(part, colour, brightness, range)
	local light = Instance.new("PointLight")
	light.Color = colour
	light.Brightness = brightness
	light.Range = range
	light.Parent = part
	return light
end

function Build.lamp(parent, frame, x, y, z, colour, brightness, range)
	local lamp = Build.box(parent, frame, x, y, z, 4, 0.4, 1.5, {
		Material = Enum.Material.Neon,
		Color = colour,
	})
	Build.light(lamp, colour, brightness, range)
	return lamp
end

function Build.gas(part, colour, rate)
	local gas = Instance.new("ParticleEmitter")
	gas.Color = ColorSequence.new(colour)
	gas.Rate = rate
	gas.Lifetime = NumberRange.new(1, 2)
	gas.Speed = NumberRange.new(3, 6)
	gas.Size = NumberSequence.new(3)
	gas.Transparency = NumberSequence.new(0.7)
	gas.SpreadAngle = Vector2.new(25, 25)
	gas.Enabled = false
	gas.Parent = part
	return gas
end

-- A standing figure. Feet sit at `cf`, which faces along its look direction.
function Build.figure(parent, name, cf, coat, face)
	local model = Instance.new("Model")
	model.Name = name
	local function limb(x, y, w, h, d, colour)
		return Build.part(model, {
			Size = Vector3.new(w, h, d),
			CFrame = cf * CFrame.new(x, y, 0),
			Color = colour,
			Material = Enum.Material.Fabric,
		})
	end
	limb(-0.55, 1.5, 0.95, 3, 1, Color3.fromRGB(15, 15, 18))
	limb(0.55, 1.5, 0.95, 3, 1, Color3.fromRGB(15, 15, 18))
	local torso = limb(0, 4.2, 2.3, 2.6, 1.2, coat)
	limb(-1.6, 4.1, 0.8, 2.8, 0.9, coat)
	limb(1.6, 4.1, 0.8, 2.8, 0.9, coat)
	local head = limb(0, 6.2, 1.3, 1.4, 1.3, face)
	head.Material = Enum.Material.SmoothPlastic
	for _, x in ipairs({ -0.3, 0.3 }) do
		Build.part(model, {
			Size = Vector3.new(0.25, 0.4, 0.1),
			CFrame = cf * CFrame.new(x, 6.3, -0.66),
			Color = Color3.new(0, 0, 0),
			Material = Enum.Material.SmoothPlastic,
		})
	end
	limb(0, 7, 2.2, 0.2, 2.2, Color3.fromRGB(12, 12, 14))
	limb(0, 7.7, 1.4, 1.4, 1.4, Color3.fromRGB(12, 12, 14))
	model.PrimaryPart = torso
	model.Parent = parent
	return model
end

function Build.prompt(part, action, object, hold)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

return Build
