-- Going down, being helped up, dying, the syringe, and turning.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)
local Enemies = require(script.Parent.Enemies)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)
local Security = require(script.Parent.Security)
local Session = require(script.Parent.Session)
local Survival = require(script.Parent.Survival)
local World = require(script.Parent.World)

local Casualty = {}

-- Where players wait, unseen, while they are out of the game.
local LIMBO = CFrame.new(0, 400, 2000)

local function say(speaker, text)
	Net.fxAll({ kind = "Dialogue", speaker = speaker, text = text, time = 6 })
end

local function lie(rec)
	local root = Session.body(rec)
	local at = root.Position
	Session.move(rec, CFrame.new(at.X, 1.2, at.Z) * CFrame.Angles(math.pi / 2, 0, 0), true)
	return Session.body(rec)
end

local function helperPrompt(rec, action, object, hold, callback)
	local root = Session.body(rec)
	local prompt = Build.prompt(root, action, object, hold)
	rec.prompt = prompt
	prompt.Triggered:Connect(function(player)
		local helper = Session.get(player)
		if helper and helper ~= rec and Session.canAct(helper) and rec.prompt == prompt then
			if (Session.body(helper).Position - root.Position).Magnitude <= Config.PromptRange then
				callback(helper)
			end
		end
	end)
end

local function clearPrompt(rec)
	if rec.prompt then
		rec.prompt:Destroy()
		rec.prompt = nil
	end
end

local function getUp(rec, health)
	clearPrompt(rec)
	rec.downed, rec.dead = false, false
	rec.fallsAt, rec.turnsAt = nil, nil
	rec.safeUntil = os.clock() + 3
	local root, humanoid = Session.body(rec)
	if root then
		humanoid.Health = health
		Session.move(rec, CFrame.new(root.Position.X, 4, root.Position.Z), false)
	end
end

local function othersStanding(rec)
	for _, other in ipairs(Session.active()) do
		if other ~= rec then
			return true
		end
	end
	return false
end

function Casualty.down(rec, source)
	if rec.downed or rec.dead then
		return
	end
	if type(source) == "table" and source.captures and not Enemies.Arena then
		Security.capture(rec)
		return
	end
	Survival.leaveHiding(rec)
	rec.downed = true
	local alone = not othersStanding(rec)
	rec.fallsAt = os.clock() + (alone and 6 or Config.DownTime)
	if not lie(rec) then
		return
	end
	-- On your own, the syringe is the only thing that can save you.
	if alone and Survival.take(rec, "Syringe") then
		Net.notice(rec.player, "You use the syringe on yourself", true)
		task.delay(3, function()
			if rec.downed and rec.player then
				getUp(rec, 50)
			end
		end)
		return
	end
	Net.notice(rec.player, "You are down. Hold on.", false)
	helperPrompt(rec, "Help up", rec.player.DisplayName, Config.ReviveHold, function()
		if rec.downed then
			getUp(rec, 35)
			Net.notice(rec.player, "You are back on your feet", true)
		end
	end)
end

local function toLimbo(rec)
	clearPrompt(rec)
	rec.dead, rec.downed = true, false
	Session.move(rec, LIMBO * CFrame.new(rec.slot * 8, 0, 0), true)
end

local function die(rec)
	clearPrompt(rec)
	rec.downed, rec.dead = false, true
	rec.fallsAt = nil
	rec.turnsAt = os.clock() + Config.BodyTime
	-- What they carried stays with them.
	local root = Session.body(rec)
	for i, item in ipairs(rec.bag) do
		Survival.drop(item, CFrame.new(root.Position + Vector3.new(math.cos(i) * 4, -0.5, math.sin(i) * 4)))
	end
	rec.bag = {}
	Survival.sendBag(rec)
	if othersStanding(rec) then
		say("Unknown radio voice", rec.player.DisplayName .. " is gone. Get a syringe into them before they turn.")
	end
	helperPrompt(rec, "Inject syringe", rec.player.DisplayName, 3, function(helper)
		if not rec.dead then
			return
		end
		if Survival.take(helper, "Syringe") then
			rec.stats.poison = false
			getUp(rec, 50)
			Profile.award(helper, "Doctor")
			Net.notice(rec.player, "You breathe in", true)
		else
			Net.notice(helper.player, "You need an antidote syringe", false)
		end
	end)
end

-- The creature takes over the body for good.
local function handOver(rec)
	local root = Session.body(rec)
	local ability = rec.abilities[1] and rec.abilities[1].id
	local name = rec.player.DisplayName
	if root then
		local at = root.Position
		Enemies.spawn("Turned", Vector3.new(at.X, 4, at.Z), { dress = root.Parent, ability = ability, name = name })
	end
	rec.turned = false
	toLimbo(rec)
	Net.notice(rec.player, "It is wearing you now. You will wake at dawn.", false)
end

local function turn(rec)
	clearPrompt(rec)
	rec.turnsAt = nil
	local root = Session.body(rec)
	if not root then
		toLimbo(rec)
		return
	end
	Net.fxAll({ kind = "Turning", at = root.Position })
	for _, other in ipairs(Session.active()) do
		Session.addStress(other, 25)
	end
	say("Unknown radio voice", "That's not " .. rec.player.DisplayName .. " any more. Run.")
	if Config.PlayerControlledInfected and othersStanding(rec) and not Enemies.Arena then
		rec.dead = false
		rec.turned = true
		rec.turnedUntil = os.clock() + Config.InfectedTime
		local mark = Instance.new("Highlight")
		mark.Name = "TurnedMark"
		mark.FillColor = Color3.fromRGB(150, 20, 20)
		mark.FillTransparency = 0.6
		mark.OutlineTransparency = 1
		mark.DepthMode = Enum.HighlightDepthMode.Occluded
		mark.Parent = root.Parent
		rec.mark = mark
		local _, humanoid = Session.body(rec)
		humanoid.Health = 100
		humanoid.WalkSpeed = rec.abilities[1] and rec.abilities[1].id == "Speed" and 25 or 18
		Session.move(rec, CFrame.new(root.Position.X, 4, root.Position.Z), false)
		Net.notice(rec.player, "You are so hungry. Hunt them.", false)
	else
		handOver(rec)
	end
end

function Casualty.step()
	local now = os.clock()
	local anyoneUp = #Session.active() > 0
	for _, rec in ipairs(Session.online()) do
		-- With nobody left to help, there is no reason to wait.
		if rec.downed and rec.fallsAt and not anyoneUp then
			rec.fallsAt = math.min(rec.fallsAt, now + 6)
		end
		if rec.downed and rec.fallsAt and now >= rec.fallsAt then
			if Session.body(rec) then
				die(rec)
			else
				toLimbo(rec)
			end
		elseif rec.dead and rec.turnsAt and now >= rec.turnsAt then
			turn(rec)
		elseif rec.turned and now >= rec.turnedUntil then
			if rec.mark then
				rec.mark:Destroy()
				rec.mark = nil
			end
			handOver(rec)
		end
	end
end

-- True when nobody is left who could still act.
function Casualty.wiped()
	local online = Session.online()
	for _, rec in ipairs(online) do
		if not rec.dead and not rec.turned then
			return false
		end
	end
	return #online > 0
end

-- Everyone who was lost wakes up again, with nothing.
function Casualty.wake(everyone)
	for _, rec in ipairs(Session.online()) do
		if everyone or rec.dead or rec.turned then
			clearPrompt(rec)
			if rec.mark then
				rec.mark:Destroy()
				rec.mark = nil
			end
			Survival.leaveHiding(rec)
			local bag, abilities = rec.bag, rec.abilities
			local lost = rec.dead or rec.turned or rec.downed
			Session.resetBody(rec)
			if not lost or everyone then
				rec.bag, rec.abilities = bag, abilities
			end
			local _, humanoid = Session.body(rec)
			if humanoid then
				humanoid.Health = 100
			end
			rec.safeUntil = os.clock() + 5
			Session.move(rec, World.atriumSpawn(rec.slot), false)
			Survival.sendBag(rec)
			if lost and not everyone then
				Net.notice(rec.player, "They have given you a new number. Start again.", false)
			end
		end
	end
end

-- Resetting your character is not a way out of dying.
local function watch(player)
	local function character(model)
		local humanoid = model:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(function()
				local rec = Session.get(player)
				if rec and Session.onDowned then
					clearPrompt(rec)
					rec.dead, rec.downed, rec.turned = true, false, false
					rec.turnsAt, rec.fallsAt = nil, nil
					rec.bag, rec.abilities = {}, {}
					rec.spawn = LIMBO * CFrame.new(rec.slot * 8, 0, 0)
					rec.frozen = true
				end
			end)
		end
	end
	player.CharacterAdded:Connect(character)
	if player.Character then
		character(player.Character)
	end
end

-- Someone who leaves while down or dead does not come back standing up.
function Casualty.left(rec)
	clearPrompt(rec)
	Survival.leaveHiding(rec)
	rec.resting, rec.mark = false, nil
	if rec.downed or rec.dead or rec.turned then
		rec.dead, rec.downed, rec.turned = true, false, false
		rec.fallsAt, rec.turnsAt = nil, nil
	end
end

function Casualty.limbo(rec)
	return LIMBO * CFrame.new(rec.slot * 8, 0, 0)
end

function Casualty.enable(on)
	Session.onDowned = on and Casualty.down or nil
end

function Casualty.start()
	Players.PlayerAdded:Connect(watch)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(watch, player)
	end
end

return Casualty
