-- Hunger, sleep, stress and energy, plus the bag, food, crafting and poison.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Build = require(script.Parent.Build)
local Facility = require(script.Parent.Facility)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)
local Session = require(script.Parent.Session)

local Survival = {}

local pickups = {}
local pickupFolder

local LOOKS = {
	food = Color3.fromRGB(196, 150, 80),
	heal = Color3.fromRGB(230, 230, 230),
	cure = Color3.fromRGB(90, 200, 160),
	upgrade = Color3.fromRGB(160, 90, 220),
}

-- The bag ------------------------------------------------------------------

function Survival.sendBag(rec)
	if not rec.player then
		return
	end
	local list = {}
	for i, item in ipairs(rec.bag) do
		list[i] = { id = item.id, known = item.known and (item.bad and "poisoned" or "safe") or nil }
	end
	Net.fx(rec.player, { kind = "Bag", items = list, abilities = rec.abilities, taint = rec.secret and not rec.spread })
end

function Survival.has(rec, id)
	for index, item in ipairs(rec.bag) do
		if item.id == id then
			return index
		end
	end
	return nil
end

function Survival.take(rec, id)
	local index = Survival.has(rec, id)
	if index then
		local item = table.remove(rec.bag, index)
		Survival.sendBag(rec)
		return item
	end
	return nil
end

function Survival.give(rec, item)
	if #rec.bag >= Config.BagSize then
		return false
	end
	table.insert(rec.bag, item)
	Survival.sendBag(rec)
	return true
end

-- Puts something on the ground, or on a desk, for anyone to pick up.
function Survival.drop(item, cf, spot)
	local info = Items.List[item.id]
	local part = Build.part(pickupFolder, {
		Name = item.id,
		Size = Vector3.new(1, 1, 1),
		CFrame = cf * CFrame.new(0, 0.5, 0),
		Color = LOOKS[info.use] or Color3.fromRGB(110, 120, 130),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local entry = { item = item, part = part, spot = spot }
	pickups[part] = entry
	if spot then
		spot.used = true
	end
	local prompt = Build.prompt(part, "Take", info.name, 0.2)
	prompt.MaxActivationDistance = 8
	prompt.Triggered:Connect(function(player)
		local rec = Session.get(player)
		if not pickups[part] or not rec or not Session.canAct(rec) or not Net.allow(player, "take", 0.15) then
			return
		end
		if (Session.body(rec).Position - part.Position).Magnitude > Config.PromptRange then
			return
		end
		if Survival.give(rec, item) then
			Survival.clear(part)
			Net.notice(player, "Picked up: " .. info.name, true)
		else
			Net.notice(player, "Your bag is full", false)
		end
	end)
	return part
end

function Survival.clear(part)
	local entry = pickups[part]
	if entry then
		pickups[part] = nil
		if entry.spot then
			entry.spot.used = nil
		end
		part:Destroy()
	end
end

function Survival.pickups()
	return pickups
end

-- An empty desk or shelf, optionally in a room that passes `test`.
function Survival.freeSpot(test)
	local free = {}
	for _, spot in ipairs(Facility.Spots) do
		if not spot.used and (not test or test(spot.room)) then
			table.insert(free, spot)
		end
	end
	return free[1] and free[math.random(#free)] or nil
end

-- Fills the wings for a new day. Later days leave less to find.
function Survival.stock(day, players)
	for part, entry in pairs(pickups) do
		if entry.spot and entry.daily then
			Survival.clear(part)
		end
	end
	local amount = math.floor((14 + players * 7) * Session.difficulty().loot * (1 - day * 0.03))
	for _ = 1, amount do
		local spot = Survival.freeSpot()
		if spot then
			local id = Rules.draw(Items.Loot[spot.room.loot], math.random)
			local bad = Items.List[id].use == "food" and id ~= "Water" and math.random() < 0.16
			pickups[Survival.drop({ id = id, bad = bad }, spot.cf, spot)].daily = true
		end
	end
	-- Nobody should starve through bad luck: a meal each, in the food rooms.
	for _ = 1, players do
		local spot = Survival.freeSpot(function(room)
			return room.loot == "Food"
		end)
		if spot then
			pickups[Survival.drop({ id = "Meal" }, spot.cf, spot)].daily = true
		end
	end
end

-- Poison -------------------------------------------------------------------

local function poisonedCount()
	local n = 0
	for _, rec in ipairs(Session.online()) do
		if rec.stats.poison then
			n = n + 1
		end
	end
	return n
end

function Survival.poison(rec)
	if rec.stats.poison then
		return
	end
	rec.stats.poison = true
	rec.spread = false
	rec.secret = false
	Net.fx(rec.player, {
		kind = "Choice",
		id = "Poison",
		title = "That food was poisoned",
		text = "Your chest burns. Do you tell the others?",
		options = { "Tell the team", "Keep it secret" },
	})
end

function Survival.answerPoison(rec, option)
	if not rec.stats.poison then
		return
	end
	if option == 1 then
		rec.secret = false
		rec.confessed = true
		Profile.award(rec, "Honest")
		Net.fxAll({ kind = "Dialogue", speaker = rec.player.DisplayName, text = "I've been poisoned. I need an antidote.", time = 6 })
	elseif not rec.confessed then
		rec.secret = true
		Net.notice(rec.player, "You can taint one item of food from your bag", false)
		Survival.sendBag(rec)
	end
end

local function cure(rec)
	rec.stats.poison = false
	rec.secret, rec.confessed = false, false
	Survival.sendBag(rec)
	Net.notice(rec.player, "The burning stops", true)
end
Survival.cure = cure

-- Using things -------------------------------------------------------------

-- Other modules add their own item uses here: decoy, upgrade.
Survival.Uses = {}
local use = Survival.Uses

function use.food(rec, info, item)
	local stats = rec.stats
	stats.hunger = math.min(100, stats.hunger + (info.hunger or 0))
	stats.energy = math.min(100, stats.energy + (info.energy or 0))
	if item.bad then
		Survival.poison(rec)
	else
		Net.notice(rec.player, "That helped", true)
	end
	return true
end

function use.heal(rec, info)
	local _, humanoid = Session.body(rec)
	if humanoid.Health >= humanoid.MaxHealth then
		Net.notice(rec.player, "You are not hurt", false)
		return false
	end
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + info.heal)
	return true
end

function use.cure(rec)
	if not rec.stats.poison then
		Net.notice(rec.player, "You are not poisoned", false)
		return false
	end
	cure(rec)
	return true
end

function use.calm(rec)
	Session.addStress(rec, -50)
	return true
end

function use.battery(rec)
	rec.torch = 100
	return true
end

function use.test(rec)
	local tested = false
	for _, item in ipairs(rec.bag) do
		if Items.List[item.id].use == "food" and not item.known then
			item.known = true
			tested = true
		end
	end
	if not tested then
		Net.notice(rec.player, "You have no untested food", false)
	end
	return tested
end

function Survival.use(rec, index)
	local item = rec.bag[index]
	local info = item and Items.List[item.id]
	local action = info and use[info.use]
	if not action then
		if info then
			Net.notice(rec.player, info.hint or "This is for crafting", false)
		end
		return
	end
	if action(rec, info, item) then
		-- The bag may have changed while the item was used.
		for i, other in ipairs(rec.bag) do
			if other == item then
				table.remove(rec.bag, i)
				break
			end
		end
	end
	Survival.sendBag(rec)
end

function Survival.discard(rec, index)
	local item = rec.bag[index]
	if item then
		table.remove(rec.bag, index)
		Survival.drop(item, Session.body(rec).CFrame * CFrame.new(0, -2.5, -3))
		Survival.sendBag(rec)
	end
end

function Survival.taint(rec, index)
	local item = rec.bag[index]
	if not item or Items.List[item.id].use ~= "food" or not rec.secret or not rec.stats.poison then
		return
	end
	if not Rules.canSpread(rec.spread, poisonedCount(), #Session.online()) then
		Net.notice(rec.player, "Not now", false)
		return
	end
	item.bad, item.known = true, nil
	rec.spread = true
	rec.tainted = item
	Profile.award(rec, "Traitor")
	Survival.sendBag(rec)
	Net.notice(rec.player, "Tainted. Drop it where someone will find it.", false)
end

function Survival.craft(rec, number)
	local recipe = Items.Recipes[number]
	if not recipe then
		return
	end
	local chosen = {}
	for _, id in ipairs(recipe.from) do
		local found
		for i, item in ipairs(rec.bag) do
			if item.id == id and not chosen[i] then
				chosen[i] = true
				found = true
				break
			end
		end
		if not found then
			Net.notice(rec.player, "You are missing " .. Items.List[id].name, false)
			return
		end
	end
	for i = #rec.bag, 1, -1 do
		if chosen[i] then
			table.remove(rec.bag, i)
		end
	end
	Survival.give(rec, { id = recipe.makes })
	Net.notice(rec.player, "Made: " .. Items.List[recipe.makes].name, true)
end

-- Rest and hiding ----------------------------------------------------------

function Survival.leaveHiding(rec)
	local spot = rec.hidden
	if spot then
		rec.hidden = nil
		spot.rec = nil
		spot.prompt.Enabled = true
		if rec.player then
			rec.player:SetAttribute("Hidden", nil)
		end
		Session.move(rec, spot.out, false)
	end
end

local function hide(rec, spot)
	if spot.rec then
		Net.notice(rec.player, "Someone is already in there", false)
	elseif not rec.hidden then
		rec.hidden = spot
		spot.rec = rec
		spot.prompt.Enabled = false
		rec.player:SetAttribute("Hidden", true)
		Session.move(rec, spot.part.CFrame, true)
	end
end

local function sleep(rec, bed)
	if rec.resting then
		return
	end
	if rec.stats.stress > 60 then
		Net.notice(rec.player, "You are too frightened to sleep", false)
		return
	end
	rec.resting = true
	Session.move(rec, bed.CFrame * CFrame.new(0, 3.5, 0), true)
	Net.fx(rec.player, { kind = "Fade", dark = true, time = 2 })
	local finish = os.clock() + Config.RestTime
	local woken = false
	while os.clock() < finish and Session.canAct(rec) do
		task.wait(0.25)
		if rec.stats.stress > 60 or rec.hurtUntil > os.clock() then
			woken = true
			break
		end
	end
	rec.resting = false
	if not rec.player then
		return
	end
	Net.fx(rec.player, { kind = "Fade", dark = false, time = 1 })
	if Session.canAct(rec) then
		if not woken then
			rec.stats.awake = 0
			Net.notice(rec.player, "You feel rested", true)
		end
		Session.move(rec, bed.CFrame * CFrame.new(0, 3, 6), false)
	end
end

-- Time ---------------------------------------------------------------------

local function speedFor(rec, now)
	local stats = rec.stats
	local speed = Config.WalkSpeed
	if rec.crouch then
		speed = Config.CrouchSpeed
	elseif rec.sprint and Rules.canSprint(stats) then
		speed = Config.SprintSpeed
	end
	if (rec.active.Speed or 0) > now then
		speed = 44
	elseif (rec.active.Agility or 0) > now then
		speed = speed + 4
	end
	if (rec.adrenalineUntil or 0) > now then
		speed = speed * 1.2
	end
	if stats.poison then
		speed = speed * 0.8
	end
	if stats.strain >= Config.StrainWarn then
		speed = speed * 0.85
	end
	return speed
end

-- `days` is how much of an in-game day has passed since the last step.
function Survival.step(dt, days, fearOf)
	local now = os.clock()
	for _, rec in ipairs(Session.online()) do
		local root, humanoid = Session.body(rec)
		if root and Session.canAct(rec) then
			local stats = rec.stats
			local v = root.AssemblyLinearVelocity
			local moving = Vector3.new(v.X, 0, v.Z).Magnitude
			stats.exhausted = (rec.exhaustedUntil or 0) > now
			Rules.tickNeeds(stats, Config, days, dt, {
				drain = Session.difficulty().drain,
				sprinting = rec.sprint and moving > 17,
				fear = fearOf(rec, root.Position),
			})
			if stats.energy <= 0 then
				rec.sprint = false
			end
			rec.noise = rec.hidden and 0 or Rules.noise(moving, rec.crouch)

			local health = 0
			if stats.poison then
				health = -Config.PoisonDamage
			elseif stats.hunger <= 0 then
				health = -0.15
			elseif stats.hunger > 40 then
				health = 0.4
			end
			if health < 0 and humanoid.Health + health * dt <= 1 then
				Session.onDowned(rec, "poison", root)
			else
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + health * dt)
			end

			humanoid.WalkSpeed = speedFor(rec, now)
			humanoid.JumpHeight = (rec.active.Agility or 0) > now and 17 or stats.energy < 8 and 4 or Config.JumpHeight
			if rec.light then
				rec.torch = math.max(0, rec.torch - dt * 100 / 600)
				if rec.torch <= 0 then
					rec.light = false
				end
			end
		end
	end
end

local shown = {}
-- Shares the bars with every client. Rounded, so little is sent.
function Survival.publish()
	for _, rec in ipairs(Session.online()) do
		local player, stats = rec.player, rec.stats
		local now = os.clock()
		local values = {
			Hunger = math.floor(stats.hunger),
			Sleep = math.floor(Rules.sleepLeft(stats, Config.SleepDays)),
			Stress = math.floor(stats.stress),
			Energy = math.floor(stats.energy),
			Strain = math.floor(stats.strain),
			Poisoned = stats.poison and (rec.confessed or false),
			Sick = stats.poison,
			Dread = math.floor(Rules.hallucination(stats.awake, Config.HallucinateAfter) * 20) / 20,
			Torch = math.ceil(rec.torch),
			Downed = rec.downed,
			Dead = rec.dead,
			Turned = rec.turned and true or false,
			Adrenaline = (rec.adrenalineUntil or 0) > now,
			CanAdrenaline = stats.stress >= Config.AdrenalineStress and rec.usedDay.Adrenaline ~= Session.State:GetAttribute("Day"),
			Shield = (rec.active.Forcefield or 0) > now,
			LightOn = rec.light or false,
		}
		shown[player] = shown[player] or {}
		for key, value in pairs(values) do
			if shown[player][key] ~= value then
				shown[player][key] = value
				player:SetAttribute(key, value)
			end
		end
	end
	for player in pairs(shown) do
		if not player.Parent then
			shown[player] = nil
		end
	end
end

local function onPrompt(part, action, object, hold, callback)
	local prompt = Build.prompt(part, action, object, hold)
	prompt.Triggered:Connect(function(player)
		local rec = Session.get(player)
		if rec and Session.canAct(rec) and Net.allow(player, "prompt", math.max(0.2, hold * 0.8)) then
			if (Session.body(rec).Position - part.Position).Magnitude <= Config.PromptRange then
				callback(rec)
			end
		end
	end)
	return prompt
end
Survival.onPrompt = onPrompt

function Survival.start()
	pickupFolder = Instance.new("Folder")
	pickupFolder.Name = "Pickups"
	pickupFolder.Parent = workspace
	for _, spot in ipairs(Facility.Lockers) do
		spot.prompt = onPrompt(spot.part, "Hide", "Locker", 0.4, function(rec)
			hide(rec, spot)
		end)
	end
	for _, bed in ipairs(Facility.Beds) do
		onPrompt(bed, "Sleep", "Bed", 0.8, function(rec)
			sleep(rec, bed)
		end)
	end
end

return Survival
