-- One record per player, kept for the life of the server so that a player who
-- drops out and comes back carries on where they left off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Net = require(script.Parent.Net)

local Session = {}

local records = {}

local state = Instance.new("Folder")
state.Name = "GameState"
state:SetAttribute("Phase", "LOADING")
state:SetAttribute("Day", 0)
state:SetAttribute("Days", Config.Days)
state:SetAttribute("DayEndsAt", 0)
state:SetAttribute("Difficulty", "Normal")
state:SetAttribute("Power", true)
state:SetAttribute("Alarm", false)
state:SetAttribute("Keys", 0)
state:SetAttribute("Evidence", 0)
state:SetAttribute("Route", "")
state:SetAttribute("BossName", "")
state:SetAttribute("BossHealth", 0)
state.Parent = ReplicatedStorage
Session.State = state

function Session.setPhase(phase)
	state:SetAttribute("Phase", phase)
end

function Session.phase()
	return state:GetAttribute("Phase")
end

function Session.get(player)
	local rec = records[player.UserId]
	if rec and rec.player == player then
		return rec
	end
	return nil
end

function Session.all()
	return records
end

function Session.online()
	local list = {}
	for _, rec in pairs(records) do
		if rec.player then
			table.insert(list, rec)
		end
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	return list
end

-- True while someone who has not got out yet may still reconnect.
function Session.awaitingRejoin()
	for _, rec in pairs(records) do
		if not rec.player and not rec.reunited and os.clock() - rec.leftAt < Config.RejoinTime then
			return true
		end
	end
	return false
end

-- Copies progress to attributes, which every client's HUD reads.
function Session.publish(rec)
	local player = rec.player
	if not player then
		return
	end
	player:SetAttribute("Objective", rec.objective)
	player:SetAttribute("Mind", rec.done.Mind)
	player:SetAttribute("Parkour", rec.done.Parkour)
	player:SetAttribute("Strength", rec.done.Strength)
	player:SetAttribute("Reunited", rec.reunited)
	player:SetAttribute("Room", rec.room or 0)
end

function Session.objective(rec, text)
	rec.objective = text
	Session.publish(rec)
end

function Session.objectiveAll(text)
	for _, rec in ipairs(Session.online()) do
		Session.objective(rec, text)
	end
end

-- Returns the root part and humanoid, or nil when the character is not alive.
function Session.body(rec)
	local character = rec.player and rec.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil
end

function Session.place(rec)
	local root = Session.body(rec)
	if not root or not rec.spawn then
		return
	end
	root.Anchored = false
	root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	rec.player.Character:PivotTo(rec.spawn)
	root.Anchored = rec.frozen
	-- Moving a character does not turn its camera, so ask the client to.
	Net.fx(rec.player, { kind = "Look", cf = rec.spawn })
end

-- Sets where the player belongs, now and after any respawn.
function Session.move(rec, cf, frozen)
	rec.spawn = cf
	rec.frozen = frozen or false
	Session.place(rec)
end

-- Everyone who can act: alive, on their feet and still human.
function Session.active()
	local list = {}
	for _, rec in ipairs(Session.online()) do
		if not rec.downed and not rec.dead and not rec.turned and Session.body(rec) then
			table.insert(list, rec)
		end
	end
	return list
end

function Session.canAct(rec)
	return not rec.downed and not rec.dead and not rec.turned and Session.body(rec) ~= nil
end

-- Set by Casualty. Called instead of killing someone during the ten days.
Session.onDowned = nil

-- `source` describes the attacker. Returns true if the blow landed.
function Session.hurt(rec, amount, source)
	local now = os.clock()
	local root, humanoid = Session.body(rec)
	if not humanoid or now < rec.hurtUntil or rec.downed or rec.dead then
		return false
	end
	if (rec.active.Forcefield or 0) > now or (rec.safeUntil or 0) > now then
		return false
	end
	if source and (rec.active.Agility or 0) > now and math.random() < 0.4 then
		Net.notice(rec.player, "Dodged", true)
		return false
	end
	rec.hurtUntil = now + Config.HurtCooldown
	if source then
		amount = amount * Session.difficulty().damage
		Net.fx(rec.player, { kind = "Hurt" })
	end
	if Session.onDowned and humanoid.Health - amount <= 0 then
		humanoid.Health = 1
		Session.onDowned(rec, source, root)
	else
		humanoid:TakeDamage(amount)
	end
	return true
end

function Session.difficulty()
	return Config.Difficulty[state:GetAttribute("Difficulty")]
end

function Session.addStress(rec, amount)
	rec.stats.stress = math.max(0, math.min(100, rec.stats.stress + amount))
end

-- A fresh body and an empty bag, as at the start of the ten days.
function Session.resetBody(rec)
	rec.stats = Rules.newStats()
	rec.bag = {}
	rec.abilities = {}
	rec.active = {}
	rec.cooldown = {}
	rec.usedDay = {}
	rec.torch = 100
	rec.light = true
	rec.downed, rec.dead, rec.turned = false, false, false
	rec.hidden, rec.cell, rec.adrenalineUntil, rec.exhaustedUntil = nil, nil, nil, nil
	rec.secret, rec.spread = false, false
end

local function onCharacter(rec, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root then
		return
	end
	humanoid.WalkSpeed = Config.WalkSpeed
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JumpHeight
	humanoid.BreakJointsOnDeath = false
	-- Roblox positions a new character just after this event, so wait it out.
	task.wait(0.2)
	if rec.player and rec.player.Character == character then
		Session.place(rec)
	end
end

local function freeSlot()
	local used = {}
	for _, rec in ipairs(Session.online()) do
		used[rec.slot] = true
	end
	for slot = 1, Config.MaxPlayers do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

-- `onJoin(rec)` decides where the player goes for the current phase.
function Session.start(onJoin)
	local function added(player)
		if records[player.UserId] and records[player.UserId].player == player then
			return
		end
		local slot = freeSlot()
		if not slot then
			player:Kick("This group already has four players.")
			return
		end
		local rec = records[player.UserId]
		if not rec then
			rec = {
				userId = player.UserId,
				done = { Mind = false, Parkour = false, Strength = false },
				reunited = false,
				objective = "",
			}
			Session.resetBody(rec)
			records[player.UserId] = rec
		end
		rec.player = player
		rec.slot = slot
		rec.ready = false
		rec.skip = false
		rec.hurtUntil = 0
		rec.sprint, rec.crouch = false, false
		onJoin(rec)
		Session.publish(rec)
		if Session.onJoined then
			Session.onJoined(rec)
		end
		player.CharacterAdded:Connect(function(character)
			onCharacter(rec, character)
		end)
		if player.Character then
			onCharacter(rec, player.Character)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		local rec = Session.get(player)
		if rec then
			rec.player = nil
			rec.leftAt = os.clock()
			if Session.onLeave then
				Session.onLeave(rec, player)
			end
		end
	end)
	Players.PlayerAdded:Connect(added)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(added, player)
	end

	Net.Skip.OnServerEvent:Connect(function(player)
		local rec = Session.get(player)
		if rec and Net.allow(player, "skip", 0.5) then
			rec.skip = true
		end
	end)
end

return Session
