-- Creatures and staff: sensing, chasing, searching, patrolling and fighting.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Facility = require(script.Parent.Facility)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)
local Rig = require(script.Parent.Rig)
local Session = require(script.Parent.Session)
local Survival = require(script.Parent.Survival)

local Enemies = {
	-- True once the capsules have opened: creatures and staff fight each other.
	Chaos = false,
	-- True during the final battle, where there are no corridors to follow.
	Arena = false,
	onAlarm = nil,
}

local LIMIT = 26
local live = {}

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function clearLine(from, to)
	return workspace:Raycast(from, to - from, Facility.Solid) == nil
end

function Enemies.all()
	return live
end

function Enemies.spawn(kind, position, options)
	options = options or {}
	local info = Rules.Creatures[kind]
	local model, root, humanoid = Rig.new(kind, CFrame.new(position), info.scale, options.dress)
	local creature = {
		kind = kind,
		info = info,
		model = model,
		root = root,
		humanoid = humanoid,
		health = info.health,
		speed = info.speed,
		damage = info.damage,
		ability = options.ability,
		state = "patrol",
		readyAt = 0,
		seenAt = 0,
		stillSince = os.clock(),
		lastPosition = position,
	}
	-- Someone who turns keeps what they drank.
	if creature.ability == "Strength" then
		creature.damage = creature.damage * 2
	elseif creature.ability == "Speed" then
		creature.speed = 25
	elseif creature.ability == "Agility" then
		creature.speed = 18
	end
	if options.name then
		model.Name = options.name
		model:SetAttribute("Was", options.name)
	end
	humanoid.WalkSpeed = creature.speed
	Rig.place(model)
	table.insert(live, creature)
	return creature
end

local function remove(creature)
	for i, other in ipairs(live) do
		if other == creature then
			table.remove(live, i)
			return
		end
	end
end

function Enemies.despawn(creature)
	remove(creature)
	creature.gone = true
	creature.model:Destroy()
end

function Enemies.clear()
	for i = #live, 1, -1 do
		Enemies.despawn(live[i])
	end
end

function Enemies.damage(creature, amount, rec)
	if creature.gone then
		return
	end
	if creature.ability == "Forcefield" then
		amount = amount * 0.5
	end
	creature.health = creature.health - amount
	creature.stunnedUntil = os.clock() + (creature.kind == "Brute" and 0.2 or 0.5)
	if creature.health <= 0 then
		remove(creature)
		creature.gone = true
		creature.model:SetAttribute("Dead", true)
		creature.humanoid.Health = 0
		Debris:AddItem(creature.model, 8)
		if rec then
			Profile.addStat(rec, "kills", 1)
			Profile.award(rec, "FirstBlood")
		end
	elseif rec then
		creature.target, creature.lastSeen = rec, Session.body(rec) and Session.body(rec).Position
		creature.state, creature.seenAt = "chase", os.clock()
	end
end

-- Everything that hears this goes to look.
function Enemies.noise(position, radius, staffOnly)
	for _, creature in ipairs(live) do
		local near = (creature.root.Position - position).Magnitude <= radius * creature.info.hearing
		if near and creature.state ~= "chase" and (not staffOnly or creature.info.staff) then
			creature.state = "investigate"
			creature.goal = position
			creature.path = nil
		end
	end
end

-- Movement -----------------------------------------------------------------

local function goTo(creature, position)
	local here = creature.root.Position
	-- Checked at knee height, so that desks count as being in the way.
	local low, lowGoal = Vector3.new(here.X, 1.5, here.Z), Vector3.new(position.X, 1.5, position.Z)
	if Enemies.Arena or ((here - position).Magnitude < 45 and clearLine(low, lowGoal)) then
		creature.path = nil
		creature.humanoid:MoveTo(position)
		return
	end
	if not creature.goalAt or (creature.goalAt - position).Magnitude > 3 then
		creature.goalAt = position
		creature.goalNode = Facility.nearestNode(position)
	end
	local goalNode = creature.goalNode
	if not creature.path or creature.pathGoal ~= goalNode then
		creature.path = Facility.route(Facility.nearestNode(here), goalNode)
		creature.pathGoal = goalNode
		creature.pathStep = 1
	end
	if not creature.path then
		return
	end
	local point = creature.path[creature.pathStep]
	while point and flat(Facility.Nodes[point].position - here).Magnitude < 4 do
		creature.pathStep = creature.pathStep + 1
		point = creature.path[creature.pathStep]
	end
	creature.humanoid:MoveTo(point and Facility.Nodes[point].position or position)
end

local function wander(creature)
	local pick
	repeat
		pick = Facility.Nodes[math.random(#Facility.Nodes)]
	until not (Facility.Restricted.CanCollide and pick.room and pick.room.name == "Restricted lab")
	creature.goal = pick.position
	creature.path = nil
end

local function unstick(creature, now)
	if (creature.root.Position - creature.lastPosition).Magnitude > 1.5 then
		creature.lastPosition = creature.root.Position
		creature.stillSince = now
	elseif now - creature.stillSince > 2.5 then
		creature.stillSince = now
		creature.humanoid.Jump = true
		creature.path = nil
		if creature.state ~= "chase" then
			creature.state = "patrol"
			wander(creature)
		end
	end
end

-- Senses -------------------------------------------------------------------

local function senses(creature, position, noise, hidden, powerOn)
	local here = creature.root.Position
	local offset = position - here
	local distance = offset.Magnitude
	if distance > 100 then
		return false
	end
	local target = { distance = distance, noise = noise, hidden = hidden, visible = false, ahead = false }
	if distance <= creature.info.sight and distance > 0 then
		local facing = flat(creature.root.CFrame.LookVector)
		target.ahead = facing.X * offset.X + facing.Z * offset.Z > -0.1 * distance
		target.visible = target.ahead and clearLine(here, position)
	end
	return Rules.senses(creature.info, target, powerOn)
end

local function nearestPlayer(creature, players, powerOn)
	local best, bestDistance
	for _, rec in ipairs(players) do
		local root = Session.body(rec)
		if root and not rec.cell then
			local distance = (root.Position - creature.root.Position).Magnitude
			local found = Enemies.Arena or senses(creature, root.Position, rec.noise or 0, rec.hidden, powerOn)
			if found and (not bestDistance or distance < bestDistance) then
				best, bestDistance = rec, distance
			end
		end
	end
	return best, bestDistance
end

local function nearestRival(creature)
	local best, bestDistance
	for _, other in ipairs(live) do
		if (other.info.staff or false) ~= (creature.info.staff or false) then
			local distance = (other.root.Position - creature.root.Position).Magnitude
			if distance < 35 and (not bestDistance or distance < bestDistance) then
				best, bestDistance = other, distance
			end
		end
	end
	return best, bestDistance
end

local function reach(creature)
	return 4 + 1.5 * (creature.info.scale or 1)
end

local function spotted(creature, rec, now)
	Session.addStress(rec, 12)
	Net.fx(rec.player, { kind = "Growl", model = creature.model, scream = creature.info.screams or false })
	if creature.info.screams and now - (creature.screamedAt or -99) > 15 then
		creature.screamedAt = now
		Enemies.noise(creature.root.Position, 90)
		for _, other in ipairs(Session.active()) do
			if (Session.body(other).Position - creature.root.Position).Magnitude < 60 then
				Session.addStress(other, 20)
			end
		end
	elseif creature.info.alarms and Enemies.onAlarm then
		Enemies.onAlarm(Session.body(rec).Position)
	end
end

local function search(creature, now)
	-- Each locker nearby is checked once per search. Some are lucky.
	for _, rec in ipairs(Session.active()) do
		local spot = rec.hidden
		if spot and creature.checked ~= spot and (spot.part.Position - creature.root.Position).Magnitude < 12 then
			creature.checked = spot
			if math.random() < 0.35 then
				Survival.leaveHiding(rec)
				Session.addStress(rec, 30)
				Net.notice(rec.player, "It found you", false)
				creature.target, creature.state, creature.seenAt = rec, "chase", now
				creature.lastSeen = Session.body(rec).Position
				return
			end
		end
	end
	if now >= creature.searchUntil then
		creature.state = "patrol"
		creature.checked = nil
		wander(creature)
	elseif not creature.goal or (creature.root.Position - creature.goal).Magnitude < 5 then
		local angle = math.random() * math.pi * 2
		creature.goal = creature.searchAt + Vector3.new(math.cos(angle) * 8, 0, math.sin(angle) * 8)
	else
		creature.humanoid:MoveTo(creature.goal)
	end
end

local function think(creature, players, powerOn, now)
	if (creature.stunnedUntil or 0) > now then
		creature.humanoid:MoveTo(creature.root.Position)
		return
	end
	unstick(creature, now)

	local rec, distance = nearestPlayer(creature, players, powerOn)
	if Enemies.Chaos then
		local rival, rivalDistance = nearestRival(creature)
		if rival and (not rec or rivalDistance < distance) then
			goTo(creature, rival.root.Position)
			if rivalDistance < reach(creature) and now >= creature.readyAt then
				creature.readyAt = now + 1.4
				Enemies.damage(rival, creature.damage)
			end
			return
		end
	end

	if rec then
		if creature.state ~= "chase" or creature.target ~= rec then
			spotted(creature, rec, now)
		end
		creature.state, creature.target, creature.seenAt = "chase", rec, now
		creature.lastSeen = Session.body(rec).Position
	end

	if creature.state == "chase" then
		local target = creature.target
		local root = Session.canAct(target) and Session.body(target)
		if not root or target.cell then
			creature.state, creature.target = "patrol", nil
			wander(creature)
			return
		end
		creature.humanoid.WalkSpeed = creature.speed * 1.15
		if creature.info.alarms and distance and distance > 8 then
			-- Scientists call for help and keep away.
			creature.state, creature.target = "patrol", nil
			wander(creature)
			return
		end
		local gap = (root.Position - creature.root.Position).Magnitude
		if gap < reach(creature) and not target.hidden then
			if now >= creature.readyAt then
				creature.readyAt = now + 1.4
				creature.model:SetAttribute("Swing", now)
				Session.hurt(target, creature.damage, { kind = creature.kind, captures = creature.info.captures })
			end
		elseif now - creature.seenAt > 4 or (creature.root.Position - creature.lastSeen).Magnitude < 4 and not rec then
			creature.state = "search"
			creature.searchAt = creature.lastSeen
			creature.searchUntil = now + 9
			creature.goal, creature.target = nil, nil
			return
		end
		goTo(creature, creature.lastSeen)
		return
	end

	creature.humanoid.WalkSpeed = creature.state == "investigate" and creature.speed or creature.speed * 0.7
	if creature.state == "search" then
		search(creature, now)
		return
	end
	if not creature.goal then
		wander(creature)
	end
	if flat(creature.root.Position - creature.goal).Magnitude < 5 then
		if creature.state == "investigate" then
			creature.state = "search"
			creature.searchAt = creature.goal
			creature.searchUntil = now + 7
			creature.goal = nil
		else
			wander(creature)
		end
		return
	end
	goTo(creature, creature.goal)
end

function Enemies.step()
	local now = os.clock()
	local players = Session.active()
	local powerOn = Session.State:GetAttribute("Power")
	local copy = { table.unpack(live) }
	for _, creature in ipairs(copy) do
		if not creature.gone then
			if not creature.model.Parent or creature.root.Position.Y < -40 then
				Enemies.despawn(creature)
			elseif creature.brain then
				creature.brain(creature, players, now)
			else
				think(creature, players, powerOn, now)
			end
		end
	end
	for _, rec in ipairs(Session.online()) do
		local chased = false
		for _, creature in ipairs(live) do
			chased = chased or (creature.state == "chase" and creature.target == rec)
		end
		if rec.chased ~= chased then
			rec.chased = chased
			rec.player:SetAttribute("Chased", chased)
		end
	end
end

-- How frightening it is to stand here. Feeds the stress bar.
function Enemies.fear(rec, position)
	local fear = 0
	for _, creature in ipairs(live) do
		local distance = (creature.root.Position - position).Magnitude
		if creature.state == "chase" and creature.target == rec and distance < 60 then
			fear = fear + 0.9
		elseif distance < 18 then
			fear = fear + 0.35
		end
	end
	if not Session.State:GetAttribute("Power") and not rec.light then
		fear = fear + 0.15
	end
	return math.min(2, fear)
end

-- Somewhere out of sight, well away from every player.
function Enemies.farNode(minimum)
	local options = {}
	for _, n in ipairs(Facility.Nodes) do
		local ok = n.room and n.room.name ~= "Restricted lab"
		for _, rec in ipairs(Session.active()) do
			ok = ok and (Session.body(rec).Position - n.position).Magnitude > minimum
		end
		if ok then
			table.insert(options, n.position)
		end
	end
	return options[1] and options[math.random(#options)] or Facility.room("Loading bay").centre
end

function Enemies.populate(day, players)
	local wanted = Rules.population(day, players, Session.difficulty().enemies)
	for _, creature in ipairs(live) do
		if wanted[creature.kind] then
			wanted[creature.kind] = wanted[creature.kind] - 1
		end
	end
	for _, kind in ipairs({ "Guard", "Scientist", "Brute", "Screamer", "Stalker", "Zombie" }) do
		if not (Enemies.Chaos and Rules.Creatures[kind].staff) then
			for _ = 1, wanted[kind] do
				if #live < LIMIT then
					Enemies.spawn(kind, Enemies.farNode(80))
				end
			end
		end
	end
end

-- Fighting back -------------------------------------------------------------

-- The nearest thing in front of a player. `list` holds { root = ... } entries.
function Enemies.inFront(root, list, range)
	local best, bestDistance
	for _, entry in ipairs(list) do
		local offset = entry.root.Position - root.Position
		local distance = offset.Magnitude
		local wide = entry.wide or 0
		local look = root.CFrame.LookVector
		if distance < range + wide and look.X * offset.X + look.Z * offset.Z > 0.2 * flat(offset).Magnitude then
			if not bestDistance or distance < bestDistance then
				best, bestDistance = entry, distance
			end
		end
	end
	return best
end

function Enemies.strike(rec)
	local root = Session.body(rec)
	local now = os.clock()
	if not root or rec.hidden or rec.cell or now < (rec.strikeAt or 0) then
		return
	end
	rec.strikeAt = now + 0.7
	Net.fx(rec.player, { kind = "Swing" })

	if rec.turned then
		-- A turned player hunts the living.
		local people = {}
		for _, other in ipairs(Session.active()) do
			table.insert(people, { root = Session.body(other), rec = other })
		end
		local victim = Enemies.inFront(root, people, 7)
		if victim then
			Session.hurt(victim.rec, 12, { kind = "Turned" })
		end
		return
	end
	if not Session.canAct(rec) or rec.stats.energy < 4 then
		return
	end
	rec.stats.energy = rec.stats.energy - 4
	local power = Survival.has(rec, "Crowbar") and 28 or 13
	if (rec.active.Strength or 0) > now then
		power = power * 3
	end
	if (rec.adrenalineUntil or 0) > now then
		power = power * 1.5
	end
	Enemies.noise(root.Position, 25)
	local target = Enemies.inFront(root, live, 7)
	if target then
		Net.fxAll({ kind = "Impact", at = target.root.Position })
		if target.onHit then
			target.onHit(power, rec)
		else
			Enemies.damage(target, power, rec)
		end
	end
end

function Survival.Uses.decoy(rec)
	local root = Session.body(rec)
	local at = root.Position + root.CFrame.LookVector * 24
	Net.fxAll({ kind = "Decoy", at = at })
	task.spawn(function()
		for _ = 1, 4 do
			Enemies.noise(at, 70)
			task.wait(2)
		end
	end)
	return true
end

return Enemies
