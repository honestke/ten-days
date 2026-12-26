-- The masked man. Two forms, and a detective who has been here before.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)
local Casualty = require(script.Parent.Casualty)
local Enemies = require(script.Parent.Enemies)
local Net = require(script.Parent.Net)
local Rig = require(script.Parent.Rig)
local Session = require(script.Parent.Session)
local World = require(script.Parent.World)

local Boss = {}

local state = Session.State
-- The fight in progress.
local fight

local function say(speaker, text, seconds)
	Net.fxAll({ kind = "Dialogue", speaker = speaker, text = text, time = seconds or 4 })
end

local function flat(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function over()
	if fight.outcome then
		return true
	end
	if Casualty.wiped() then
		fight.outcome = "Wiped"
	elseif fight.form == 2 and fight.health <= 0 then
		fight.outcome = "Fight"
	elseif fight.gateOpen then
		-- Out means everyone still standing has gone through.
		local people = Session.active()
		local out = #people > 0
		for _, rec in ipairs(people) do
			local p = World.ArenaFrame:PointToObjectSpace(Session.body(rec).Position)
			out = out and p.Z < -70 and math.abs(p.X) < 14
		end
		if out then
			fight.outcome = "Run"
		end
	end
	return fight.outcome ~= nil
end

-- Waits, and says whether the fight ended meanwhile.
local function pause(seconds)
	local finish = os.clock() + seconds
	while os.clock() < finish do
		if over() then
			return true
		end
		task.wait(0.1)
	end
	return over()
end

local function showHealth()
	state:SetAttribute("BossHealth", math.max(0, math.floor(fight.health / fight.most * 100)))
end

local function nearest()
	local best, bestDistance
	for _, rec in ipairs(Session.active()) do
		local distance = flat(Session.body(rec).Position, fight.boss.root.Position)
		if not bestDistance or distance < bestDistance then
			best, bestDistance = rec, distance
		end
	end
	return best, bestDistance
end

local function anyone()
	local people = Session.active()
	return people[1] and people[math.random(#people)]
end

-- A warning ring, then the blow. A good jump clears the ones that shake
-- the ground.
local function blast(at, radius, delay, damage, jumpable)
	Net.fxAll({ kind = "Ring", at = Vector3.new(at.X, 0.2, at.Z), radius = radius, time = delay })
	if pause(delay) then
		return true
	end
	Net.fxAll({ kind = "Blast", at = at, radius = radius })
	for _, rec in ipairs(Session.active()) do
		local p = Session.body(rec).Position
		if flat(p, at) < radius and not (jumpable and p.Y > 5.5) then
			Session.hurt(rec, damage, { kind = "Boss" })
		end
	end
	return false
end

local ATTACK = {}

function ATTACK.Throw()
	local target = anyone()
	if not target then
		return
	end
	local boss = fight.boss
	-- A creature if one is close enough to grab, and otherwise a crate.
	local thrown
	for _, creature in ipairs(Enemies.all()) do
		if creature ~= boss and flat(creature.root.Position, boss.root.Position) < 18 then
			thrown = creature
			break
		end
	end
	local aim = Session.body(target).Position
	local from = boss.root.Position + Vector3.new(0, 6, 0)
	local missile
	if thrown then
		say("The masked man", "Make yourself useful!", 2)
		Enemies.damage(thrown, 10000)
		missile = thrown.root
		missile.Anchored = true
	else
		missile = Build.part(workspace, {
			Size = Vector3.new(4, 4, 4),
			Color = Color3.fromRGB(110, 78, 46),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
		})
		Debris:AddItem(missile, 4)
	end
	missile.CFrame = CFrame.new(from)
	TweenService:Create(missile, TweenInfo.new(1.1, Enum.EasingStyle.Linear), { CFrame = CFrame.new(aim) * CFrame.Angles(4, 2, 0) }):Play()
	blast(aim, 8, 1.1, fight.form == 1 and 18 or 26)
end

function ATTACK.Summon()
	if #Enemies.all() > 6 then
		return ATTACK.Slam()
	end
	say(fight.form == 1 and "The masked man" or "", fight.form == 1 and "Places, everyone!" or "ROAR", 2)
	local kinds = fight.form == 1 and { "Zombie", "Zombie", "Screamer" } or { "Zombie", "Stalker", "Brute" }
	for i = 1, math.min(4, 1 + #Session.active()) do
		-- Never right on top of someone.
		local at, clear
		for try = 1, 12 do
			local angle = i * 1.6 + try * 0.7 + math.random()
			at = World.ArenaFrame.Position + Vector3.new(math.cos(angle) * 55, 3, math.sin(angle) * 55)
			clear = true
			for _, rec in ipairs(Session.active()) do
				clear = clear and flat(Session.body(rec).Position, at) > 35
			end
			if clear then
				break
			end
		end
		Enemies.spawn(kinds[math.random(#kinds)], at)
	end
end

function ATTACK.Slam()
	local big = fight.form == 2
	blast(fight.boss.root.Position, big and 26 or 17, big and 1.2 or 1.4, big and 32 or 22, true)
end

function ATTACK.Charge()
	local target = nearest()
	if not target then
		return
	end
	local boss = fight.boss
	local from, to = boss.root.Position, Session.body(target).Position
	-- Rings mark the whole line, so players know which way to jump clear.
	for i = 1, 4 do
		local step = i / 4
		Net.fxAll({
			kind = "Ring",
			at = Vector3.new(from.X + (to.X - from.X) * step, 0.2, from.Z + (to.Z - from.Z) * step),
			radius = 7,
			time = 1,
		})
	end
	if pause(1) then
		return
	end
	boss.humanoid.WalkSpeed = 60
	fight.goal = to
	local finish = os.clock() + 1.6
	while os.clock() < finish and flat(boss.root.Position, to) > 6 do
		for _, rec in ipairs(Session.active()) do
			if flat(Session.body(rec).Position, boss.root.Position) < 8 then
				Session.hurt(rec, 30, { kind = "Boss" })
			end
		end
		if pause(0.1) then
			break
		end
	end
	fight.goal = nil
	boss.humanoid.WalkSpeed = boss.speed
end

-- His last act in human form: hold someone close and blow up.
local function destruct()
	local boss = fight.boss
	fight.shielded = true
	local victim, distance = nearest()
	say("The masked man", "If I cannot have an audience, then nobody can!", 4)
	if victim and distance < 60 then
		fight.held = { rec = victim, pulls = 0, damage = 0 }
		local root = Session.body(victim)
		Session.move(victim, CFrame.new(boss.root.Position + Vector3.new(0, 0.5, 3)), true)
		if root then
			victim.player:SetAttribute("Held", true)
		end
		Net.notice(victim.player, "He has you! Struggle!", false)
	end
	Net.fxAll({ kind = "Ring", at = Vector3.new(boss.root.Position.X, 0.2, boss.root.Position.Z), radius = 22, time = 6 })
	local finish = os.clock() + 6
	while os.clock() < finish do
		if fight.held and (fight.held.pulls >= 14 or fight.held.damage >= 60 or not fight.held.rec.player) then
			Boss.letGo()
		end
		if pause(0.1) then
			break
		end
	end
	local held = fight.held
	Boss.letGo()
	if fight.outcome then
		return
	end
	Net.fxAll({ kind = "Blast", at = boss.root.Position, radius = 22 })
	for _, rec in ipairs(Session.active()) do
		if flat(Session.body(rec).Position, boss.root.Position) < 22 then
			Session.hurt(rec, held and held.rec == rec and 85 or 45, { kind = "Boss" })
		end
	end
end

function Boss.letGo()
	local held = fight and fight.held
	if held then
		fight.held = nil
		if held.rec.player then
			held.rec.player:SetAttribute("Held", nil)
			local root = Session.body(held.rec)
			if root then
				local at = root.Position
				Session.move(held.rec, CFrame.new(at.X, 4, at.Z + 6), false)
			end
		end
	end
end

function Boss.struggle(rec)
	if fight and fight.held and fight.held.rec == rec then
		fight.held.pulls = fight.held.pulls + 1
	end
end

local function spawnBoss(kind, position)
	local boss = Enemies.spawn(kind, position)
	boss.wide = 2 * boss.info.scale
	boss.onHit = function(power, rec)
		if fight.held then
			fight.held.damage = fight.held.damage + power
		end
		if not fight.shielded then
			fight.health = fight.health - power
			showHealth()
		end
		if rec and fight.form == 1 then
			fight.angry = rec
		end
	end
	-- Walks at whoever is closest and swings when they are in reach.
	boss.brain = function(creature, _, now)
		if fight.goal then
			creature.humanoid:MoveTo(fight.goal)
			return
		end
		if fight.shielded or fight.busy then
			creature.humanoid:MoveTo(creature.root.Position)
			return
		end
		local rec, distance = nearest()
		if rec then
			creature.humanoid:MoveTo(Session.body(rec).Position)
			if distance < 4 + 2 * creature.info.scale and now >= creature.readyAt then
				creature.readyAt = now + 1.8
				creature.model:SetAttribute("Swing", now)
				Session.hurt(rec, creature.damage, { kind = "Boss" })
			end
		end
	end
	fight.boss = boss
end

local function startForm(form, position)
	local players = #Session.online()
	fight.form = form
	fight.most = Config.BossHealth[form] + Config.BossHealthPerPlayer[form] * (players - 1)
	fight.health = fight.most
	spawnBoss(form == 1 and "Unmasked" or "Monster", position)
	state:SetAttribute("BossName", form == 1 and "THE MASKED MAN" or "WHAT WAS UNDER THE MASK")
	showHealth()
end

local function detective()
	local model, root, humanoid = Rig.new("Detective", World.arenaSpawn(4) * CFrame.new(8, 0, 0))
	model.Name = "Detective"
	humanoid.WalkSpeed = 17
	Rig.place(model)
	local mine = fight
	fight.detective = model
	task.spawn(function()
		while fight == mine and not mine.outcome do
			task.wait(2)
			if fight ~= mine or mine.outcome or not model.Parent then
				break
			end
			local boss = mine.boss
			if boss and not boss.gone and not mine.shielded then
				local offset = root.Position - boss.root.Position
				-- Keeps his distance and keeps shooting.
				if offset.Magnitude < 24 then
					humanoid:MoveTo(root.Position + offset.Unit * 14)
				elseif offset.Magnitude > 45 then
					humanoid:MoveTo(boss.root.Position + offset.Unit * 34)
				end
				Net.fxAll({ kind = "Shot", from = root.Position, to = boss.root.Position })
				boss.onHit(mine.revealed and 26 or 9)
			end
		end
	end)
end

local function transform()
	local at = fight.boss.root.Position
	fight.shielded = true
	Net.fxAll({ kind = "Transform", model = fight.boss.model, at = at })
	say("The masked man", "You think this... is my FACE?", 4)
	if pause(5) then
		return
	end
	Enemies.despawn(fight.boss)
	startForm(2, Vector3.new(at.X, 7, at.Z))
	Net.fxAll({ kind = "Blast", at = at, radius = 30 })
	if pause(2) then
		return
	end

	-- The detective's secret.
	say("Detective", "Get behind me. He can't hurt what he already broke.", 4)
	if pause(4) then
		return
	end
	fight.revealed = true
	local glow = Instance.new("Highlight")
	glow.FillColor = Color3.fromRGB(120, 255, 220)
	glow.FillTransparency = 0.5
	glow.Parent = fight.detective
	for _, rec in ipairs(Session.active()) do
		rec.safeUntil = os.clock() + 10
		Net.fx(rec.player, { kind = "Pulse", colour = Color3.fromRGB(120, 255, 220) })
	end
	say("Detective", "I was Subject 0. I got out on day ten. I came back for the rest of you.", 6)
	fight.shielded = false
	fight.formTwoAt = os.clock()
end

local function openGate()
	fight.gateOpen = true
	World.ArenaGate.CanCollide = false
	TweenService:Create(World.ArenaGate, TweenInfo.new(3), { CFrame = World.ArenaFrame * CFrame.new(0, 29, -78) }):Play()
	say("Detective", "The gate is open! Fight or run, but choose now!", 5)
	Session.objectiveAll("Run for the gate, or finish him")
end

local function soldiers()
	say("Soldier", "Army! Everybody get down!", 4)
	for i = 1, 4 do
		local model = Rig.new("Soldier", World.ArenaFrame * CFrame.new(i * 8 - 20, 4, -60) * CFrame.Angles(0, math.pi, 0))
		Rig.place(model)
		Debris:AddItem(model, 30)
		Net.fxAll({ kind = "Shot", from = model.PrimaryPart.Position, to = fight.boss.root.Position })
	end
	Net.fxAll({ kind = "Blast", at = World.ArenaGate.Position, radius = 20 })
	fight.outcome = "Held"
end

local function reset()
	World.ArenaGate.CanCollide = true
	World.ArenaGate.CFrame = World.ArenaFrame * CFrame.new(0, 10, -78)
end

-- Runs the whole battle. Returns "Fight", "Run", "Held" or "Wiped".
function Boss.fight(route)
	reset()
	fight = { route = route, shielded = true }
	startForm(1, World.ArenaFrame.Position + Vector3.new(0, 4, -40))
	detective()
	say("The masked man", route == "Escape" and "Leaving before the finale? How rude." or "They are at my door because of you.", 4)
	pause(4)
	say("The masked man", "You wanted to see my face. Look.", 4)
	pause(4)
	say("Detective", "I'm the voice on the radio. Watch the rings on the ground, and hit him when he stops!", 5)
	fight.shielded = false

	local began = os.clock()
	while not over() do
		if fight.form == 1 then
			if fight.health <= fight.most * 0.12 or os.clock() - began > 240 then
				destruct()
				if not fight.outcome then
					transform()
				end
			else
				local list = { "Throw", "Summon", "Slam", "Slam", "Throw" }
				fight.busy = true
				ATTACK[list[math.random(#list)]]()
				fight.busy = false
				pause(3.2)
			end
		else
			local elapsed = os.clock() - (fight.formTwoAt or os.clock())
			if route == "Escape" and not fight.gateOpen and elapsed > Config.SurviveBossTime * 0.8 then
				openGate()
			elseif route == "Rescue" and elapsed > Config.SurviveBossTime then
				soldiers()
				break
			end
			local list = { "Slam", "Charge", "Throw", "Summon", "Charge" }
			local raging = fight.health < fight.most * 0.35
			if raging and not fight.raging then
				fight.raging = true
				Net.fxAll({ kind = "Title", text = "HE IS LOSING CONTROL" })
			end
			fight.busy = true
			ATTACK[list[math.random(#list)]]()
			fight.busy = false
			pause(raging and 1.3 or 2.6)
		end
	end

	Boss.letGo()
	local outcome = fight.outcome
	local boss, model = fight.boss, fight.detective
	if outcome == "Fight" then
		Net.fxAll({ kind = "Blast", at = boss.root.Position, radius = 30 })
		boss.brain = function() end
		boss.model:SetAttribute("Dead", true)
		boss.humanoid.Health = 0
		say("Detective", "It's over. Come on. Let's go home.", 5)
		task.wait(5)
	elseif outcome ~= "Wiped" then
		say("Detective", "Go! I'll be right behind you!", 4)
		task.wait(4)
	end
	state:SetAttribute("BossName", "")
	model:Destroy()
	return outcome
end

return Boss
