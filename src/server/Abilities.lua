-- Beakers, the four experimental abilities and Adrenaline Mode.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Build = require(script.Parent.Build)
local Facility = require(script.Parent.Facility)
local Net = require(script.Parent.Net)
local Session = require(script.Parent.Session)
local Survival = require(script.Parent.Survival)

local Abilities = {}

local beakers = {}

local COLOURS = {
	Strength = Color3.fromRGB(230, 90, 60),
	Speed = Color3.fromRGB(90, 170, 255),
	Forcefield = Color3.fromRGB(120, 255, 220),
	Agility = Color3.fromRGB(200, 240, 90),
}

local function find(rec, id)
	for _, ability in ipairs(rec.abilities) do
		if ability.id == id then
			return ability
		end
	end
	return nil
end

function Abilities.isActive(rec, id)
	return (rec.active[id] or 0) > os.clock()
end

local function upgrade(rec, ability)
	if ability.level >= 3 then
		Net.notice(rec.player, "That ability is as strong as it gets", false)
		return false
	end
	ability.level = ability.level + 1
	Net.notice(rec.player, Items.Abilities[ability.id].name .. " is now level " .. string.format("%d", ability.level), true)
	return true
end

-- Drinking a beaker you already know makes it stronger. A third ability
-- pushes out the first.
function Abilities.learn(rec, id)
	local known = find(rec, id)
	if known then
		upgrade(rec, known)
	else
		if #rec.abilities >= Config.MaxAbilities then
			table.remove(rec.abilities, 1)
		end
		table.insert(rec.abilities, { id = id, level = 1 })
		Net.notice(rec.player, "You gained " .. Items.Abilities[id].name, true)
	end
	rec.stats.strain = math.min(100, rec.stats.strain + 10)
	Net.fx(rec.player, { kind = "Pulse", colour = COLOURS[id] })
	Survival.sendBag(rec)
end

function Survival.Uses.upgrade(rec)
	local lowest
	for _, ability in ipairs(rec.abilities) do
		if not lowest or ability.level < lowest.level then
			lowest = ability
		end
	end
	if not lowest then
		Net.notice(rec.player, "It needs an ability to work on. Find a beaker.", false)
		return false
	end
	return upgrade(rec, lowest)
end

local function placeBeaker(id)
	local spot = Survival.freeSpot(function(room)
		return room.name ~= "Restricted lab"
	end)
	if not spot then
		return
	end
	spot.used = true
	local part = Build.part(workspace, {
		Name = "Beaker",
		Size = Vector3.new(0.9, 1.6, 0.9),
		CFrame = spot.cf * CFrame.new(0, 0.8, 0),
		Color = COLOURS[id],
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		CanCollide = false,
	})
	Build.light(part, COLOURS[id], 1.2, 10)
	beakers[part] = spot
	Survival.onPrompt(part, "Drink", "Beaker: " .. Items.Abilities[id].name, 1, function(rec)
		if beakers[part] then
			beakers[part] = nil
			spot.used = nil
			part:Destroy()
			Abilities.learn(rec, id)
		end
	end)
end

function Abilities.stock(day, players)
	for i = 1, day == 1 and players + 3 or 1 do
		placeBeaker(day == 1 and Items.AbilityNames[(i - 1) % 4 + 1] or Items.AbilityNames[math.random(4)])
	end
end

function Abilities.clear()
	for part, spot in pairs(beakers) do
		spot.used = nil
		part:Destroy()
	end
	beakers = {}
end

function Abilities.activate(rec, slot)
	local ability = rec.abilities[slot]
	if not ability then
		return
	end
	local info = Items.Abilities[ability.id]
	local now = os.clock()
	local day = Session.State:GetAttribute("Day")
	if rec.overstrained then
		Net.notice(rec.player, "Your body cannot take any more yet", false)
		return
	elseif info.daily and rec.usedDay[ability.id] == day then
		Net.notice(rec.player, info.name .. " works once a day", false)
		return
	elseif (rec.cooldown[ability.id] or 0) > now or rec.stats.energy < 10 then
		return
	end
	local length = info.time * (0.75 + 0.25 * ability.level)
	if (rec.adrenalineUntil or 0) > now then
		length = length * 1.3
	end
	rec.active[ability.id] = now + length
	rec.usedDay[ability.id] = day
	rec.cooldown[ability.id] = now + length + (info.cooldown or 0)
	rec.stats.energy = rec.stats.energy - 10
	rec.stats.strain = math.min(100, rec.stats.strain + info.strain)
	Net.fx(rec.player, { kind = "Ability", slot = slot, time = length, cooldown = info.cooldown or 0, colour = COLOURS[ability.id] })

	local root = Session.body(rec)
	local glow = Instance.new("Highlight")
	glow.FillColor = COLOURS[ability.id]
	glow.OutlineColor = COLOURS[ability.id]
	glow.FillTransparency = 0.8
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = root.Parent
	local bubble
	if ability.id == "Forcefield" then
		bubble = Instance.new("ForceField")
		bubble.Parent = root.Parent
	end
	task.delay(length, function()
		glow:Destroy()
		if bubble then
			bubble:Destroy()
		end
	end)

	if rec.stats.strain >= 100 then
		rec.overstrained = true
		Session.hurt(rec, 20)
		Net.notice(rec.player, "Something tears. Rest before you use it again.", false)
	elseif rec.stats.strain >= Config.StrainWarn then
		Net.notice(rec.player, "Your muscles are starting to give", false)
	end
end

function Abilities.adrenaline(rec)
	local now = os.clock()
	local day = Session.State:GetAttribute("Day")
	if rec.stats.stress < Config.AdrenalineStress or rec.usedDay.Adrenaline == day then
		return
	end
	rec.usedDay.Adrenaline = day
	rec.adrenalineUntil = now + Config.AdrenalineTime
	rec.stats.energy = 100
	Net.fx(rec.player, { kind = "Pulse", colour = Color3.fromRGB(255, 60, 40) })
	Net.notice(rec.player, "ADRENALINE", true)
	task.delay(Config.AdrenalineTime, function()
		if rec.player and Session.canAct(rec) then
			rec.stats.energy = 5
			rec.stats.stress = 20
			rec.exhaustedUntil = os.clock() + Config.ExhaustTime
			Net.notice(rec.player, "It wears off all at once", false)
		end
	end)
end

-- Super Speed into a wall hurts.
function Abilities.step()
	local now = os.clock()
	for _, rec in ipairs(Session.active()) do
		local root = Session.body(rec)
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if (rec.active.Speed or 0) > now then
			if (rec.lastSpeed or 0) > 34 and speed < 12 then
				local hit = workspace:Raycast(root.Position, rec.lastDirection * 5, Facility.Solid)
				if hit and Session.hurt(rec, 15) then
					Net.notice(rec.player, "You hit the wall at full speed", false)
				end
			end
		end
		if speed > 1 then
			rec.lastDirection = Vector3.new(v.X, 0, v.Z).Unit
		end
		rec.lastSpeed = speed
		if rec.overstrained and rec.stats.strain < 50 then
			rec.overstrained = false
		end
	end
end

return Abilities
