-- One record per player, kept for the life of the server so that a player who
-- drops out and comes back carries on where they left off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)

local Session = {}

local records = {}

local state = Instance.new("Folder")
state.Name = "GameState"
state:SetAttribute("Phase", "LOADING")
state:SetAttribute("Day", 0)
state:SetAttribute("Days", Config.Days)
state:SetAttribute("DayEndsAt", 0)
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

function Session.hurt(rec, amount)
	local now = os.clock()
	local _, humanoid = Session.body(rec)
	if not humanoid or now < rec.hurtUntil then
		return false
	end
	rec.hurtUntil = now + Config.HurtCooldown
	humanoid:TakeDamage(amount)
	return true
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
			records[player.UserId] = rec
		end
		rec.player = player
		rec.slot = slot
		rec.ready = false
		rec.skip = false
		rec.hurtUntil = 0
		onJoin(rec)
		Session.publish(rec)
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
