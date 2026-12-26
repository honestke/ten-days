-- The bars, objective, countdown, abilities, boss health and teammates.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"))
local Ui = require(script.Parent.Ui)

local Hud = {}

local player = Players.LocalPlayer
local rgb = Color3.fromRGB

local BARS = {
	{ "Health", rgb(190, 48, 44) },
	{ "Hunger", rgb(206, 146, 66) },
	{ "Sleep", rgb(104, 124, 200) },
	{ "Energy", rgb(214, 204, 92) },
	{ "Stress", rgb(170, 92, 190) },
	{ "Strain", rgb(200, 110, 90) },
}

local abilities = {}
local timers = {}

function Hud.setAbilities(list)
	abilities = list
end

-- Shows an ability running, then cooling down.
function Hud.abilityUsed(slot, length, cooldown)
	local now = os.clock()
	timers[slot] = { ends = now + length, ready = now + length + cooldown }
end

function Hud.start(gui)
	local state = ReplicatedStorage:WaitForChild("GameState")

	local objective = Ui.label(gui, {
		Position = UDim2.new(0, 20, 0, 60),
		Size = UDim2.new(0.42, 0, 0, 60),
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
		Size = UDim2.fromOffset(300, 30),
		TextSize = 24,
	})

	local function bar(parent, props, colour)
		local back = Ui.new("Frame", props, parent)
		back.BackgroundColor3 = Ui.Ink
		back.BackgroundTransparency = 0.35
		back.BorderSizePixel = 0
		return back, Ui.new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = colour,
			BorderSizePixel = 0,
		}, back)
	end

	local bars = {}
	for i, spec in ipairs(BARS) do
		local row = #BARS - i
		local back, fill = bar(gui, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 84, 1, -20 - row * 19),
			Size = UDim2.new(0.15, 0, 0, 8),
		}, spec[2])
		local label = Ui.label(gui, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 20, 1, -14 - row * 19),
			Size = UDim2.fromOffset(60, 18),
			TextSize = 15,
			TextStrokeTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = spec[1],
		})
		bars[spec[1]] = { back = back, fill = fill, label = label }
	end

	local slots = {}
	for i = 1, 2 do
		slots[i] = Ui.label(gui, {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, i == 1 and -92 or 92, 1, -18),
			Size = UDim2.fromOffset(176, 40),
			BackgroundColor3 = Ui.Ink,
			BackgroundTransparency = 0.35,
			TextSize = 15,
			TextStrokeTransparency = 1,
		})
	end
	local hint = Ui.label(gui, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -66),
		Size = UDim2.new(0.4, 0, 0, 44),
		TextSize = 18,
	})

	local team = Ui.label(gui, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 62),
		Size = UDim2.new(0.3, 0, 0, 120),
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local bossBack, bossFill = bar(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.new(0.4, 0, 0, 12),
	}, Ui.Blood)

	local function healthOf(who)
		local humanoid = who.Character and who.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.MaxHealth <= 0 then
			return 0
		end
		return math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
	end

	local function teammate(who, phase)
		local status
		if who:GetAttribute("Turned") then
			status = "TURNED"
		elseif who:GetAttribute("Dead") then
			status = "lost"
		elseif who:GetAttribute("Downed") then
			status = "DOWN"
		elseif phase == "ROOMS" and not who:GetAttribute("Reunited") then
			status = "somewhere else"
		else
			status = string.format("%d%%", math.floor(healthOf(who) * 100))
			if who:GetAttribute("Poisoned") then
				status = status .. "  poisoned"
			end
		end
		return who.DisplayName .. "  " .. status
	end

	local function advice()
		if player:GetAttribute("Held") then
			return "Tap SPACE to break free"
		elseif player:GetAttribute("Turned") then
			return "You have turned. Click to strike."
		elseif player:GetAttribute("Dead") then
			return "You are lost. You will wake at dawn, or sooner if someone has a syringe."
		elseif player:GetAttribute("Downed") then
			return #Players:GetPlayers() > 1 and "You are down. A teammate can help you up." or "You are down."
		elseif player:GetAttribute("Hidden") then
			return "Hidden. SPACE to get out."
		elseif player:GetAttribute("CanAdrenaline") then
			return "Q: Adrenaline"
		end
		return ""
	end

	local function refresh()
		local phase = state:GetAttribute("Phase")
		local cutscene = phase == "CIRCUS" or phase == "VAN" or phase == "END"
		local living = phase == "SURVIVE" or phase == "BOSS"
		objective.Visible = not cutscene
		team.Visible = not cutscene
		objective.Text = player:GetAttribute("Objective") or ""

		for name, item in pairs(bars) do
			local value = name == "Health" and healthOf(player) * 100 or player:GetAttribute(name) or 0
			local show = not cutscene and (name == "Health" or living)
			item.back.Visible, item.label.Visible = show, show
			item.fill.Size = UDim2.fromScale(math.clamp(value / 100, 0, 1), 1)
			-- High is bad for stress and strain, and low is bad for the rest.
			local worry = (name == "Stress" or name == "Strain") and value > 60 or value < 25 and name ~= "Stress" and name ~= "Strain"
			item.label.TextColor3 = worry and rgb(255, 130, 110) or Ui.Paper
		end

		for name, label in pairs(marks) do
			local done = player:GetAttribute(name)
			label.Visible = phase == "ROOMS" and not player:GetAttribute("Reunited")
			label.Text = name .. (done and ": done" or ": to do")
			label.TextColor3 = done and Ui.Good or Ui.Paper
		end

		local now = os.clock()
		for i, slot in ipairs(slots) do
			local ability = abilities[i]
			slot.Visible = living and ability ~= nil
			if ability then
				local timer = timers[i]
				local text = string.format("[%d] %s %s", i, Items.Abilities[ability.id].name, string.rep("I", ability.level))
				slot.TextColor3 = Ui.Paper
				if timer and now < timer.ends then
					text = text .. string.format("\n%ds left", math.ceil(timer.ends - now))
					slot.TextColor3 = Ui.Good
				elseif timer and now < timer.ready then
					text = text .. string.format("\nready in %ds", math.ceil(timer.ready - now))
					slot.TextColor3 = Ui.Dim
				end
				slot.Text = text
			end
		end
		hint.Text = living and advice() or ""

		local boss = state:GetAttribute("BossName")
		bossBack.Visible = boss ~= ""
		clock.Visible = phase == "SURVIVE" or boss ~= ""
		if boss ~= "" then
			clock.Text = boss
			bossFill.Size = UDim2.fromScale(math.clamp(state:GetAttribute("BossHealth") / 100, 0, 1), 1)
		elseif clock.Visible then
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
		if living and state:GetAttribute("Route") == "Rescue" then
			table.insert(lines, string.format("Evidence  %d%%", state:GetAttribute("Evidence")))
		elseif living and state:GetAttribute("Keys") > 0 then
			table.insert(lines, string.format("Keys  %d/6", state:GetAttribute("Keys")))
		end
		if living and not state:GetAttribute("Power") then
			table.insert(lines, "Power out")
		end
		if living and state:GetAttribute("Alarm") then
			table.insert(lines, "ALARM")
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
