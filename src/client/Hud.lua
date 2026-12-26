-- Health, objective, challenge progress, day countdown and teammates.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)

local Hud = {}

local player = Players.LocalPlayer

function Hud.start(gui)
	local state = ReplicatedStorage:WaitForChild("GameState")

	local objective = Ui.label(gui, {
		Position = UDim2.new(0, 20, 0, 60),
		Size = UDim2.new(0.42, 0, 0, 48),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local marks = {}
	for i, name in ipairs({ "Mind", "Parkour", "Strength" }) do
		marks[name] = Ui.label(gui, {
			Position = UDim2.new(0, 20, 0, 88 + i * 22),
			Size = UDim2.fromOffset(200, 22),
			TextSize = 18,
			TextStrokeTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end

	local clock = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(260, 30),
		TextSize = 24,
	})

	local bar = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -24),
		Size = UDim2.new(0.22, 0, 0, 10),
		BackgroundColor3 = Ui.Ink,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, gui)
	local fill = Ui.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.Blood,
		BorderSizePixel = 0,
	}, bar)
	Ui.label(bar, {
		Position = UDim2.new(0, 0, 0, -24),
		Size = UDim2.fromOffset(120, 22),
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Health",
	})

	local team = Ui.label(gui, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 60),
		Size = UDim2.new(0.3, 0, 0, 120),
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
	})

	local function healthOf(who)
		local humanoid = who.Character and who.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.MaxHealth <= 0 then
			return 0
		end
		return math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
	end

	local function teammate(who, phase)
		local status
		if healthOf(who) <= 0 then
			status = "down"
		elseif phase == "ROOMS" and not who:GetAttribute("Reunited") then
			status = "somewhere else"
		else
			status = string.format("%d%%", math.floor(healthOf(who) * 100))
		end
		return who.DisplayName .. "  " .. status
	end

	local function refresh()
		local phase = state:GetAttribute("Phase")
		local cutscene = phase == "CIRCUS" or phase == "VAN"
		objective.Visible = not cutscene
		bar.Visible = not cutscene
		team.Visible = not cutscene
		objective.Text = player:GetAttribute("Objective") or ""
		fill.Size = UDim2.fromScale(healthOf(player), 1)

		for name, label in pairs(marks) do
			local done = player:GetAttribute(name)
			label.Visible = phase == "ROOMS" and not player:GetAttribute("Reunited")
			label.Text = name .. (done and ": done" or ": to do")
			label.TextColor3 = done and Ui.Good or Ui.Paper
		end

		clock.Visible = phase == "SURVIVE"
		if clock.Visible then
			local left = math.max(0, state:GetAttribute("DayEndsAt") - workspace:GetServerTimeNow())
			clock.Text = string.format(
				"Day %d of %d   %02d:%02d",
				state:GetAttribute("Day"),
				state:GetAttribute("Days"),
				math.floor(left / 60),
				math.floor(left % 60)
			)
		end

		local lines = {}
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				table.insert(lines, teammate(other, phase))
			end
		end
		team.Text = table.concat(lines, "\n")
	end

	task.spawn(function()
		while true do
			refresh()
			task.wait(0.2)
		end
	end)
end

return Hud
