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

-- Scenery shapes: never solid, never in the way of a click or a line of sight.
function Build.loose(parent, size, cf, props)
	local all = { Size = size, CFrame = cf, CanCollide = false, CanTouch = false, CanQuery = false }
	for key, value in pairs(props or {}) do
		all[key] = value
	end
	return Build.part(parent, all)
end

function Build.decor(parent, frame, x, y, z, w, h, d, props)
	return Build.loose(parent, Vector3.new(w, h, d), frame * CFrame.new(x, y + h / 2, z), props)
end

-- An upright cylinder; y is its underside.
function Build.tube(parent, frame, x, y, z, height, width, props)
	local cf = frame * CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	local part = Build.loose(parent, Vector3.new(height, width, width), cf, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- A round bar from one point to another.
function Build.rod(parent, a, b, width, props)
	local middle = (a + b) / 2
	local flat = math.abs(a.X - b.X) + math.abs(a.Z - b.Z)
	local cf = flat < 0.01 and CFrame.new(middle) * CFrame.Angles(0, 0, math.pi / 2)
		or CFrame.lookAt(middle, b) * CFrame.Angles(0, math.pi / 2, 0)
	local part = Build.loose(parent, Vector3.new((b - a).Magnitude, width, width), cf, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- An egg shape of any proportions.
function Build.blob(parent, cf, size, props)
	local part = Build.loose(parent, size, cf, props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Any flat triangle, made from two wedges back to back.
function Build.triangle(parent, a, b, c, props)
	local ab, ac, bc = b - a, c - a, c - b
	local x, y, z = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if x > y and x > z then
		a, c = c, a
	elseif y > z and y > x then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	for i, side in ipairs({ ab, ac }) do
		local depth = math.abs(side:Dot(back))
		if depth > 0.01 then
			local way = i == 1 and 1 or -1
			Build.loose(
				parent,
				Vector3.new(0.12, height, depth),
				CFrame.fromMatrix(a + side / 2, right * way, up, back * way),
				{ Color = props.Color, Material = props.Material, ClassName = "WedgePart" }
			)
		end
	end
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
	Build.decor(parent, frame, x, y + 0.3, z, 4.6, 0.35, 2.1, {
		Color = Color3.fromRGB(52, 54, 56),
		Material = Enum.Material.Metal,
		CastShadow = false,
	})
	return lamp
end

function Build.gas(part, colour, rate)
	local gas = Instance.new("ParticleEmitter")
	gas.Color = ColorSequence.new(colour)
	gas.Rate = rate
	gas.Lifetime = NumberRange.new(1, 2)
	gas.Speed = NumberRange.new(3, 6)
	gas.Texture = "rbxasset://textures/particles/smoke_main.dds"
	gas.Size = NumberSequence.new(2, 6)
	gas.Transparency = NumberSequence.new(0.55, 1)
	gas.Rotation = NumberRange.new(0, 360)
	gas.RotSpeed = NumberRange.new(-40, 40)
	gas.SpreadAngle = Vector2.new(25, 25)
	gas.Enabled = false
	gas.Parent = part
	return gas
end

-- A standing figure. Feet sit at `cf`, which faces along its look direction.
function Build.figure(parent, name, cf, coat, face)
	local model = Instance.new("Model")
	model.Name = name
	local cloth = { Color = coat, Material = Enum.Material.Fabric }
	local dark = { Color = Color3.fromRGB(16, 16, 20), Material = Enum.Material.Fabric }
	local gold = { Color = Color3.fromRGB(196, 152, 74), Material = Enum.Material.Metal }
	local mask = { Color = face, Material = Enum.Material.SmoothPlastic, Reflectance = 0.05 }
	local function at(x, y, z)
		return (cf * CFrame.new(x, y, z)).Position
	end

	local torso = Build.part(model, {
		Size = Vector3.new(2, 2.4, 1.1),
		CFrame = cf * CFrame.new(0, 4.2, 0),
		Transparency = 1,
	})
	Build.blob(model, cf * CFrame.new(0, 4.5, 0), Vector3.new(2.4, 2.4, 1.4), cloth)
	Build.blob(model, cf * CFrame.new(0, 3.3, 0), Vector3.new(1.9, 1.8, 1.2), cloth)
	for _, side in ipairs({ -1, 1 }) do
		Build.rod(model, at(side * 0.5, 3, 0), at(side * 0.55, 0.3, 0), 0.8, dark)
		Build.blob(model, cf * CFrame.new(side * 0.55, 0.25, -0.25), Vector3.new(0.8, 0.5, 1.5), dark)
		Build.rod(model, at(side * 1.1, 5.2, 0), at(side * 1.6, 3.9, -0.1), 0.65, cloth)
		Build.rod(model, at(side * 1.6, 3.9, -0.1), at(side * 1.5, 2.9, -0.5), 0.55, cloth)
		Build.blob(model, cf * CFrame.new(side * 1.1, 5.2, 0), Vector3.new(0.95, 0.8, 0.95), cloth)
		Build.blob(model, cf * CFrame.new(side * 1.48, 2.7, -0.6), Vector3.new(0.55, 0.6, 0.55), mask)
		-- Coat tails, lapels and the holes in the mask.
		Build.loose(model, Vector3.new(0.9, 2.2, 0.15), cf * CFrame.new(side * 0.5, 2.1, 0.55) * CFrame.Angles(-0.12, 0, 0), cloth)
		Build.loose(model, Vector3.new(0.3, 1.3, 0.1), cf * CFrame.new(side * 0.3, 4.7, -0.68) * CFrame.Angles(0, 0, side * 0.3), gold)
		Build.blob(model, cf * CFrame.new(side * 0.28, 6.3, -0.62), Vector3.new(0.3, 0.42, 0.24), { Color = Color3.new(0, 0, 0) })
	end
	for i = 0, 2 do
		Build.blob(model, cf * CFrame.new(0, 4.3 - i * 0.5, -0.7), Vector3.new(0.2, 0.2, 0.15), gold)
	end
	Build.tube(model, cf, 0, 5.4, 0, 0.5, 0.7, dark)
	Build.blob(model, cf * CFrame.new(0, 6.2, 0), Vector3.new(1.35, 1.6, 1.4), mask)
	-- A thin smile.
	for i = -2, 2 do
		Build.blob(model, cf * CFrame.new(i * 0.13, 5.78 + i * i * 0.03, -0.6), Vector3.new(0.16, 0.07, 0.16), { Color = Color3.fromRGB(120, 16, 20) })
	end
	Build.tube(model, cf, 0, 6.85, 0, 0.15, 2.3, dark)
	Build.tube(model, cf, 0, 6.9, 0, 1.6, 1.4, dark)
	Build.tube(model, cf, 0, 7, 0, 0.3, 1.45, { Color = Color3.fromRGB(140, 24, 32), Material = Enum.Material.Fabric })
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
