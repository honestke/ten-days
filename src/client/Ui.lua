-- Shared look for every bit of interface.
local Ui = {
	Paper = Color3.fromRGB(226, 222, 208),
	Dim = Color3.fromRGB(150, 148, 140),
	Ink = Color3.fromRGB(12, 13, 14),
	Blood = Color3.fromRGB(176, 42, 38),
	Good = Color3.fromRGB(128, 214, 146),
}

function Ui.new(class, props, parent)
	local object = Instance.new(class)
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Ui.label(parent, props)
	local all = {
		BackgroundTransparency = 1,
		Font = Enum.Font.SpecialElite,
		TextColor3 = Ui.Paper,
		TextSize = 20,
		TextStrokeTransparency = 0.6,
		TextWrapped = true,
		Text = "",
	}
	for key, value in pairs(props) do
		all[key] = value
	end
	return Ui.new("TextLabel", all, parent)
end

return Ui
