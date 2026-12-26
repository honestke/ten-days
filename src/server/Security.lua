-- Alarms, cameras, capture, power, restricted doors and the random events.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Build = require(script.Parent.Build)
local Enemies = require(script.Parent.Enemies)
local Facility = require(script.Parent.Facility)
local Net = require(script.Parent.Net)
local Session = require(script.Parent.Session)
local Survival = require(script.Parent.Survival)

local Security = {}

local state = Session.State
local alarmUntil = 0
local camerasBlindUntil = 0
local flickerUntil
local shutUntil
local hazards = {}
local hunt

local function announce(text)
	Net.fxAll({ kind = "Dialogue", speaker = "Facility announcement", text = text, time = 6 })
end

function Security.alarm(position)
	local now = os.clock()
	if now >= alarmUntil then
		announce("Subject sighted. Security, respond.")
	end
	alarmUntil = now + Config.AlarmTime
	state:SetAttribute("Alarm", true)
	Enemies.noise(position, 140, true)
end
Enemies.onAlarm = Security.alarm

-- Capture --------------------------------------------------------------------

function Security.capture(rec)
	local _, humanoid = Session.body(rec)
	humanoid.Health = 35
	rec.cell = os.clock() + Config.CellTime
	rec.safeUntil = rec.cell
	Session.move(rec, Facility.CellSpawn, false)
	Net.notice(rec.player, "Recaptured. Force the lock, or wait for help.", false)
	Net.fxAll({ kind = "Dialogue", speaker = "Facility announcement", text = rec.player.DisplayName .. " has been returned to detention.", time = 5 })
end

local function release(rec)
	rec.cell = nil
	rec.safeUntil = os.clock() + 4
	Session.move(rec, Facility.CellOut, false)
	Net.notice(rec.player, "The door gives way", true)
end

-- Power ----------------------------------------------------------------------

local function applyPower(on)
	state:SetAttribute("Power", on)
	Facility.setPower(on)
end

-- For good. The capsules open and the staff lose control.
function Security.shutDown()
	Enemies.Chaos = true
	flickerUntil = nil
	applyPower(false)
	announce("Main supply lost. Capsule hall is open. All staff, evacuate. All staff, ev--")
	local kinds = { "Zombie", "Brute", "Zombie", "Stalker", "Zombie", "Screamer" }
	for i, capsule in ipairs(Facility.Capsules) do
		capsule.glass.Transparency = 1
		capsule.glass.CanCollide = false
		capsule.glass:FindFirstChildOfClass("PointLight").Enabled = false
		Enemies.spawn(kinds[i], capsule.spawn)
	end
end

-- Events -----------------------------------------------------------------------

local EVENTS = {}

function EVENTS.PowerCut()
	if state:GetAttribute("Power") then
		flickerUntil = os.clock() + 25
		applyPower(false)
		announce("Power fault. Stand by for reset.")
	end
end

function EVENTS.Lockdown()
	shutUntil = os.clock() + 25
	Facility.setShutters(true)
	announce("Emergency lockdown. All wings are sealed.")
end

function EVENTS.Breach()
	announce("Containment breach in the laboratories.")
	for _ = 1, 1 + #Session.online() do
		Enemies.spawn(math.random() < 0.3 and "Stalker" or "Zombie", Facility.room("Capsule hall").centre + Vector3.new(math.random(-6, 6), 0, 0))
	end
end

function EVENTS.PatrolChange()
	announce("Patrol routes have changed. Report anything that moves.")
	Enemies.spawn("Guard", Enemies.farNode(60))
	Enemies.noise(Facility.Nodes[Facility.Hub[math.random(4)]].position, 400, true)
end

function EVENTS.BadFood()
	announce("Kitchen staff: the last delivery was contaminated. Do not serve it.")
	local left = 3
	for _, entry in pairs(Survival.pickups()) do
		if left > 0 and Items.List[entry.item.id].use == "food" and not entry.item.bad then
			entry.item.bad = true
			left = left - 1
		end
	end
end

function EVENTS.Accident()
	local rooms = { "Serum lab", "Surgery", "Medical room", "Research office" }
	local room = Facility.room(rooms[math.random(#rooms)])
	announce("Chemical leak: " .. room.name .. ". Do not enter.")
	local vent = Build.box(workspace, room.frame, 0, 0, 0, 12, 0.1, 12, { Color = Color3.fromRGB(120, 150, 60), CanCollide = false })
	Build.gas(vent, Color3.fromRGB(170, 210, 90), 60).Enabled = true
	table.insert(hazards, { part = vent, centre = room.centre, untilTime = os.clock() + 30 })
end

function EVENTS.Ambush()
	local players = Session.active()
	if players[1] then
		local at = Session.body(players[math.random(#players)]).Position
		local best, bestGap
		for _, n in ipairs(Facility.Nodes) do
			local gap = math.abs((n.position - at).Magnitude - 45)
			if n.room and n.room.name ~= "Restricted lab" and (not bestGap or gap < bestGap) then
				best, bestGap = n.position, gap
			end
		end
		Enemies.spawn("Stalker", best)
		Enemies.noise(at, 60)
	end
end

local NAMES = { "PowerCut", "Lockdown", "Breach", "PatrolChange", "BadFood", "Accident", "Ambush" }

function Security.event(name)
	EVENTS[name]()
end

-- The masked man walks the halls for a while. He cannot be hurt.
function Security.maskedHunt(seconds)
	if hunt or Enemies.Arena then
		return
	end
	Net.fxAll({ kind = "Dialogue", speaker = "The masked man", text = "I can hear you breathing, my little guests.", time = 6 })
	hunt = { creature = Enemies.spawn("Masked", Enemies.farNode(70)), untilTime = os.clock() + seconds }
	local players = Session.active()
	if players[1] then
		Enemies.noise(Session.body(players[math.random(#players)]).Position, 400)
	end
end

-- Two surprises a day, and the masked man every third day.
function Security.planDay(day, length)
	local plan = {}
	for i = 1, 2 do
		table.insert(plan, { at = length * (0.2 + 0.35 * (i - 1) + math.random() * 0.2), name = NAMES[math.random(#NAMES)] })
	end
	if day % 3 == 0 then
		table.insert(plan, { at = length * 0.5, name = "Masked" })
	end
	return plan
end

function Security.runPlan(plan, elapsed)
	for i = #plan, 1, -1 do
		if elapsed >= plan[i].at then
			local entry = table.remove(plan, i)
			if entry.name == "Masked" then
				Security.maskedHunt(80)
			else
				EVENTS[entry.name]()
			end
		end
	end
end

local function sweepCameras(now)
	if not state:GetAttribute("Power") or now < camerasBlindUntil then
		return
	end
	local players = Session.active()
	for _, camera in ipairs(Facility.Cameras) do
		-- Only cameras with somebody near them need to turn.
		local near = {}
		for _, rec in ipairs(players) do
			local position = Session.body(rec) and Session.body(rec).Position
			if position and (position - camera.frame.Position).Magnitude < 130 then
				table.insert(near, { rec = rec, position = position })
			end
		end
		if near[1] then
			-- Looks back up its corridor, swinging from side to side.
			local cf = camera.frame * CFrame.Angles(0, math.pi + math.sin(now * 0.6 + camera.phase) * 0.6, 0)
			camera.part.CFrame = cf
			local look = cf.LookVector
			for _, entry in ipairs(near) do
				local rec = entry.rec
				local offset = entry.position - cf.Position
				local distance = offset.Magnitude
				local ahead = (look.X * offset.X + look.Z * offset.Z) / math.max(distance, 0.1)
				if distance < 55 and ahead > 0.86 and not rec.hidden and not rec.cell and now >= alarmUntil then
					if workspace:Raycast(cf.Position, offset, Facility.Solid) == nil then
						Net.notice(rec.player, "A camera has seen you", false)
						Session.addStress(rec, 10)
						Security.alarm(entry.position)
					end
				end
			end
		end
	end
end

function Security.step()
	local now = os.clock()
	if state:GetAttribute("Alarm") and now >= alarmUntil then
		state:SetAttribute("Alarm", false)
	end
	if flickerUntil and now >= flickerUntil then
		flickerUntil = nil
		applyPower(true)
	end
	if shutUntil and now >= shutUntil then
		shutUntil = nil
		Facility.setShutters(false)
	end
	if hunt and now >= hunt.untilTime then
		if not hunt.creature.gone then
			Enemies.despawn(hunt.creature)
		end
		hunt = nil
	end
	for i = #hazards, 1, -1 do
		local hazard = hazards[i]
		if now >= hazard.untilTime then
			hazard.part:Destroy()
			table.remove(hazards, i)
		else
			for _, rec in ipairs(Session.active()) do
				if (Session.body(rec).Position - hazard.centre).Magnitude < 14 then
					Session.hurt(rec, 5)
				end
			end
		end
	end
	for _, rec in ipairs(Session.online()) do
		if rec.cell and now >= rec.cell then
			release(rec)
		end
	end
	sweepCameras(now)
end

local function eachPrompt(name, callback)
	Facility.Prompts[name].Triggered:Connect(function(player)
		local rec = Session.get(player)
		local prompt = Facility.Prompts[name]
		if rec and Session.canAct(rec) and Net.allow(player, "console", 0.5) then
			if (Session.body(rec).Position - prompt.Parent.Position).Magnitude <= Config.PromptRange then
				callback(rec)
			end
		end
	end)
end
Security.eachPrompt = eachPrompt

function Security.reset()
	Enemies.Chaos, Enemies.Arena = false, false
	alarmUntil, camerasBlindUntil, flickerUntil, shutUntil, hunt = 0, 0, nil, nil, nil
	for _, hazard in ipairs(hazards) do
		hazard.part:Destroy()
	end
	hazards = {}
	state:SetAttribute("Alarm", false)
	applyPower(true)
	Facility.setShutters(false)
	for _, capsule in ipairs(Facility.Capsules) do
		capsule.glass.Transparency = 0.55
		capsule.glass.CanCollide = true
		capsule.glass:FindFirstChildOfClass("PointLight").Enabled = true
	end
	Facility.Restricted.CanCollide = true
	Facility.Restricted.Transparency = 0
	Facility.Prompts.Restricted.Enabled = true
end

function Security.start()
	eachPrompt("Cameras", function(rec)
		camerasBlindUntil = os.clock() + 240
		Net.notice(rec.player, "The cameras are showing yesterday", true)
	end)
	eachPrompt("Cell", function()
		for _, rec in ipairs(Session.online()) do
			if rec.cell then
				release(rec)
			end
		end
	end)
	eachPrompt("Restricted", function(rec)
		if Survival.has(rec, "Keycard") or (rec.active.Strength or 0) > os.clock() then
			Facility.Restricted.CanCollide = false
			Facility.Restricted.Transparency = 0.9
			Facility.Prompts.Restricted.Enabled = false
			Enemies.noise(Facility.Restricted.Position, 60)
		else
			Net.notice(rec.player, "You need a keycard, or a lot more strength", false)
		end
	end)
end

return Security
