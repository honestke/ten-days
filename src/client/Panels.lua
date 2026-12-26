-- Windows that free the mouse: the bag, choices, documents and the ending.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Items = require(Shared:WaitForChild("Items"))
local Ui = require(script.Parent.Ui)

local Panels = {}

local rgb = Color3.fromRGB
local bag = { items = {}, abilities = {}, taint = false }
local profile = { achievements = {}, documents = {}, lights = {}, endings = 0, stats = {} }
local bagFrame, act

local function window(gui, size, z)
	local frame = Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = size,
		BackgroundColor3 = Ui.Ink,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = z,
	}, gui)
	Ui.new("UIStroke", { Color = Ui.Dim, Thickness = 1 }, frame)
	-- Small screens get the whole window, scaled to fit.
	Ui.new("UISizeConstraint", { MinSize = Vector2.new(280, 160) }, frame)
	return frame
end

local function button(parent, text, position, size, z, action)
	local b = Ui.new("TextButton", {
		Position = position,
		Size = size,
		BackgroundColor3 = rgb(48, 50, 50),
		BorderSizePixel = 0,
		TextColor3 = Ui.Paper,
		Font = Enum.Font.SpecialElite,
		TextSize = 16,
		TextWrapped = true,
		Text = text,
		-- Frees the mouse, which first person otherwise locks.
		Modal = true,
		ZIndex = z,
	}, parent)
	b.Activated:Connect(action)
	return b
end

-- The bag ------------------------------------------------------------------

local tab = "Bag"
local content

local function drawBag()
	for i = 1, Config.BagSize do
		local item = bag.items[i]
		local y = (i - 1) * 34
		local info = item and Items.List[item.id]
		Ui.label(content, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(0.5, 0, 0, 30),
			TextSize = 17,
			TextStrokeTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = not item and Ui.Dim or item.known == "poisoned" and rgb(255, 120, 100) or item.known == "safe" and Ui.Good or Ui.Paper,
			Text = info and info.name .. (item.known and " (" .. item.known .. ")" or "") or "empty",
			ZIndex = 11,
		})
		if item then
			if info.use then
				button(content, "Use", UDim2.new(0.52, 0, 0, y), UDim2.new(0.14, 0, 0, 30), 11, function()
					act("use", i)
				end)
			end
			button(content, "Drop", UDim2.new(0.68, 0, 0, y), UDim2.new(0.14, 0, 0, 30), 11, function()
				act("drop", i)
			end)
			if bag.taint and info.use == "food" then
				button(content, "Taint", UDim2.new(0.84, 0, 0, y), UDim2.new(0.16, 0, 0, 30), 11, function()
					act("taint", i)
				end)
			end
		end
	end
end

local function drawCrafting()
	for i, recipe in ipairs(Items.Recipes) do
		local names = {}
		for _, id in ipairs(recipe.from) do
			table.insert(names, Items.List[id].name)
		end
		local y = (i - 1) * 44
		Ui.label(content, {
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(0.76, 0, 0, 40),
			TextSize = 15,
			TextStrokeTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = Items.List[recipe.makes].name .. "\n" .. table.concat(names, " + "),
			ZIndex = 11,
		})
		button(content, "Make", UDim2.new(0.8, 0, 0, y + 4), UDim2.new(0.2, 0, 0, 32), 11, function()
			act("craft", i)
		end)
	end
end

local function drawRecords()
	local names = {}
	for name in pairs(Items.Achievements) do
		table.insert(names, name)
	end
	table.sort(names)
	local lines = {}
	local documents = 0
	for _ in pairs(profile.documents) do
		documents = documents + 1
	end
	table.insert(lines, string.format("Endings %d/4   Documents %d/%d   Creatures beaten %d", profile.endings, documents, #Items.Documents, profile.stats.kills or 0))
	for _, name in ipairs(names) do
		table.insert(lines, (profile.achievements[name] and "[x] " or "[  ] ") .. Items.Achievements[name])
	end
	Ui.label(content, {
		Size = UDim2.new(1, 0, 0, 220),
		TextSize = 14,
		TextStrokeTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = table.concat(lines, "\n"),
		ZIndex = 11,
	})
	for i, light in ipairs(Items.Lights) do
		local open = profile.lights[light.id]
		local pass = light.pass and Config.Passes[light.pass] or 0
		local b = button(content, light.id .. (open and "" or pass > 0 and "\nbuy" or "\nlocked"), UDim2.new((i - 1) / 6, 2, 0, 232), UDim2.new(1 / 6, -4, 0, 44), 11, function()
			if open then
				act("lamp", light.id)
			elseif pass > 0 then
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass)
			end
		end)
		b.TextSize = 13
		b.TextColor3 = open and light.colour or Ui.Dim
	end
end

local DRAW = { Bag = drawBag, Craft = drawCrafting, Records = drawRecords }

local function redraw()
	if bagFrame.Visible then
		content:ClearAllChildren()
		DRAW[tab]()
	end
end

function Panels.toggleBag()
	bagFrame.Visible = not bagFrame.Visible
	redraw()
end

function Panels.setBag(fx)
	bag = fx
	redraw()
end

function Panels.setProfile(fx)
	profile = fx
	redraw()
end

function Panels.start(gui, send)
	act = send
	local handlers = {}
	bagFrame = window(gui, UDim2.fromOffset(460, 350), 10)
	for i, name in ipairs({ "Bag", "Craft", "Records" }) do
		button(bagFrame, name, UDim2.fromOffset(14 + (i - 1) * 104, 12), UDim2.fromOffset(98, 32), 11, function()
			tab = name
			redraw()
		end)
	end
	button(bagFrame, "Close [B]", UDim2.new(1, -112, 0, 12), UDim2.fromOffset(98, 32), 11, Panels.toggleBag)
	content = Ui.new("Frame", {
		Position = UDim2.fromOffset(14, 56),
		Size = UDim2.new(1, -28, 1, -64),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, bagFrame)

	-- A decision with two answers -------------------------------------------
	local choice = window(gui, UDim2.fromOffset(420, 220), 14)
	local title = Ui.label(choice, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 30), TextSize = 22, ZIndex = 15 })
	local text = Ui.label(choice, { Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 90), TextSize = 17, TextStrokeTransparency = 1, ZIndex = 15 })
	local asked
	local answers = {}
	for i = 1, 2 do
		answers[i] = button(choice, "", UDim2.new((i - 1) * 0.5, i == 1 and 16 or 6, 1, -62), UDim2.new(0.5, -22, 0, 46), 15, function()
			choice.Visible = false
			act("choose" .. asked, i)
		end)
	end
	function handlers.Choice(fx)
		asked = fx.id
		title.Text, text.Text = fx.title, fx.text
		answers[1].Text, answers[2].Text = fx.options[1], fx.options[2]
		choice.Visible = true
	end

	local page = window(gui, UDim2.fromOffset(400, 260), 12)
	page.BackgroundColor3 = rgb(226, 216, 188)
	local pageText = Ui.label(page, {
		Position = UDim2.fromOffset(20, 16),
		Size = UDim2.new(1, -40, 1, -84),
		TextColor3 = rgb(40, 34, 28),
		TextStrokeTransparency = 1,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 13,
	})
	button(page, "Put it away", UDim2.new(0.5, -70, 1, -58), UDim2.fromOffset(140, 42), 13, function()
		page.Visible = false
	end)
	function handlers.Document(fx)
		pageText.Text = fx.title .. "\n\n" .. fx.text
		page.Visible = true
	end

	local final = Ui.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 20,
	}, gui)
	local finalTitle = Ui.label(final, { Position = UDim2.fromScale(0.1, 0.24), Size = UDim2.new(0.8, 0, 0, 70), TextSize = 46, TextColor3 = Ui.Blood, ZIndex = 21 })
	local finalText = Ui.label(final, { Position = UDim2.fromScale(0.2, 0.42), Size = UDim2.new(0.6, 0, 0.4, 0), TextSize = 21, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21 })
	function handlers.Ending(fx)
		bagFrame.Visible, choice.Visible, page.Visible = false, false, false
		finalTitle.Text = fx.title
		finalText.Text = fx.text .. (fx.secret and "\n\n" .. fx.secret or "") .. "\n\nThe park opens again in a moment."
		final.Visible = true
		task.wait(22)
		final.Visible = false
	end
	return handlers
end

return Panels
