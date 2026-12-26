-- Runs a whole game: the park, the rooms, ten days, the last fight and the
-- ending. Then it starts again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Abilities = require(script.Parent.Abilities)
local Actions = require(script.Parent.Actions)
local Boss = require(script.Parent.Boss)
local Build = require(script.Parent.Build)
local Casualty = require(script.Parent.Casualty)
local Enemies = require(script.Parent.Enemies)
local Facility = require(script.Parent.Facility)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)
local Rooms = require(script.Parent.Rooms)
local Security = require(script.Parent.Security)
local Session = require(script.Parent.Session)
local Survival = require(script.Parent.Survival)
local World = require(script.Parent.World)

local Story = {}

local skipping = false
local fxNow = { gas = false, shake = false }

local function everyone(test)
	local online = Session.online()
	for _, rec in ipairs(online) do
		if not test(rec) then
			return false
		end
	end
	return #online > 0
end

-- Waits, unless every player has voted to skip the introduction.
local function beat(seconds)
	local finish = os.clock() + seconds
	while os.clock() < finish and not skipping do
		skipping = everyone(function(rec)
			return rec.skip
		end)
		task.wait(0.1)
	end
end

local function say(speaker, text, seconds)
	if skipping then
		return
	end
	Net.fxAll({ kind = "Dialogue", speaker = speaker, text = text, time = seconds })
	beat(seconds)
end

local function fade(dark, seconds)
	Net.fxAll({ kind = "Fade", dark = dark, time = seconds })
	task.wait(seconds)
end

local function effect(name, on)
	fxNow[name] = on
	Net.fxAll({ kind = "Effect", name = name, on = on })
end

-- Where someone goes when they join, or rejoin, part way through.
local function onJoin(rec)
	local phase = Session.phase()
	if phase == "CIRCUS" then
		rec.objective = ""
		Session.move(rec, World.CircusSeats[rec.slot], true)
	elseif phase == "VAN" then
		rec.objective = ""
		Session.move(rec, World.VanSeats[rec.slot], true)
	elseif phase == "ROOMS" and not rec.reunited then
		Rooms.assign(rec)
	elseif phase == "ROOMS" then
		Session.move(rec, World.atriumSpawn(rec.slot), false)
	elseif phase == "REUNION" or phase == "SURVIVE" or phase == "BOSS" or phase == "END" then
		rec.reunited = true
		rec.objective = Story.objective or ""
		if rec.dead then
			Session.move(rec, Casualty.limbo(rec), true)
		elseif phase == "BOSS" or phase == "END" then
			Session.move(rec, World.arenaSpawn(rec.slot), false)
		else
			Session.move(rec, World.atriumSpawn(rec.slot), false)
		end
	else
		rec.objective = "Find the masked man at the circus tent"
		Session.move(rec, World.ParkSpawn * CFrame.new(rec.slot * 3 - 7.5, 0, 0), false)
	end
end

local gatherBy

local function preparePark()
	World.HostPrompt.Triggered:Connect(function(player)
		local rec = Session.get(player)
		local root = rec and Session.body(rec)
		if not root or rec.ready or Session.phase() ~= "PARK" then
			return
		end
		if (root.Position - World.HostPrompt.Parent.Position).Magnitude > Config.PromptRange then
			return
		end
		rec.ready = true
		Session.objective(rec, "Wait for the others")
		if not gatherBy then
			gatherBy = os.clock() + Config.GatherTimeout
			Net.fxAll({
				kind = "Dialogue",
				speaker = "The masked man",
				text = "Come in, come in. The front row is reserved for you.",
				time = 5,
			})
		end
	end)

	local levels = { "Story", "Normal", "Nightmare" }
	local level = 2
	local function showLevel()
		Session.State:SetAttribute("Difficulty", levels[level])
		World.DifficultyLabel.Text = "TONIGHT'S SHOW\n" .. string.upper(levels[level])
	end
	World.DifficultyPrompt.Triggered:Connect(function(player)
		if Session.phase() == "PARK" and Net.allow(player, "difficulty", 0.3) then
			level = level % 3 + 1
			showLevel()
		end
	end)
	showLevel()
end

local function park()
	gatherBy = nil
	World.setMood("Park")
	Session.setPhase("PARK")
	while true do
		task.wait(0.2)
		if gatherBy and #Session.online() > 0 then
			local allReady = everyone(function(rec)
				return rec.ready
			end)
			if allReady or os.clock() >= gatherBy then
				return
			end
		end
	end
end

local function seatAll(seats)
	for _, rec in ipairs(Session.online()) do
		Session.move(rec, seats[rec.slot], true)
	end
end

local function circus()
	fade(true, 1)
	for _, rec in ipairs(Session.online()) do
		rec.skip = false
	end
	Session.setPhase("CIRCUS")
	Session.objectiveAll("")
	World.setMood("Dark")
	seatAll(World.CircusSeats)
	fade(false, 1.5)
	say("The masked man", "Welcome, honoured guests. You are just in time.", 4)
	say("The masked man", "Tonight's act has only ever been seen once by each audience.", 5)
	say("The masked man", "Watch closely. Breathe slowly.", 4)
	for _, gas in ipairs(World.CircusGas) do
		gas.Enabled = true
	end
	effect("gas", true)
	say("You", "What is that smell?", 4)
	say("The masked man", "And now... you disappear.", 5)
	fade(true, 2)
	for _, gas in ipairs(World.CircusGas) do
		gas.Enabled = false
	end
end

local function van()
	Session.setPhase("VAN")
	seatAll(World.VanSeats)
	effect("shake", true)
	fade(false, 2)
	say("Driver", "They're waking up.", 3)
	say("The masked man", "Let them. They won't remember any of this.", 5)
	say("Radio", "Gate four is open. Rooms are ready for the new subjects.", 5)
	fade(true, 1.5)
	effect("shake", false)
	effect("gas", false)
end

local function rooms()
	Session.setPhase("ROOMS")
	for _, rec in ipairs(Session.online()) do
		Rooms.assign(rec)
	end
	fade(false, 2)
	Net.fxAll({ kind = "Dialogue", speaker = "You", text = "Where am I? I can't remember how I got here.", time = 6 })
	repeat
		task.wait(0.2)
		for _, rec in ipairs(Session.online()) do
			local root = Session.body(rec)
			local free = rec.done.Mind and rec.done.Parkour and rec.done.Strength
			if free and not rec.reunited and root and World.inAtrium(root.Position) then
				rec.reunited = true
				rec.spawn = World.atriumSpawn(rec.slot)
				Profile.award(rec, "Reunited")
				Session.objective(rec, "Wait here for anyone else who got out")
			end
		end
	until not Session.awaitingRejoin() and everyone(function(rec)
		return rec.reunited
	end)
end

local function reunion()
	Session.setPhase("REUNION")
	Story.objective = "Listen"
	Session.objectiveAll(Story.objective)
	-- The intro may have been skipped, but this scene still plays.
	skipping = false
	for _, rec in ipairs(Session.online()) do
		rec.skip = false
	end
	World.AlarmLight.Brightness = 2
	if #Session.online() > 1 then
		say("You", "You were locked up too? How many of us are there?", 5)
	else
		say("You", "Four rooms. So where are the others?", 5)
	end
	say("Facility announcement", "Attention. Subjects have left their holding rooms. Lockdown is in effect.", 6)
	say("Unknown radio voice", "If anyone can hear this, stay alive. I can bring help, but I need ten days.", 7)
	World.AlarmLight.Brightness = 0
end

-- The ten days --------------------------------------------------------------

local docs, sent, loose = {}, 0, {}
local vote
local finale
local lastVoteDay = 0

local function dayLength()
	return RunService:IsStudio() and Config.StudioDayLength or Config.DayLength
end

local function setObjective()
	local route = Session.State:GetAttribute("Route")
	local text
	if route == "Escape" then
		local keys = Session.State:GetAttribute("Keys")
		if not Enemies.Chaos then
			text = "Shut down the main supply in the power station (Security)"
		elseif keys < Config.Keys then
			text = "Find the six keys (" .. string.format("%d", keys) .. "/6). The last is in the restricted lab"
		else
			text = "Open the final gate in Gate control (Security)"
		end
	elseif route == "Rescue" then
		text = "Stay alive until help arrives. Send documents from the Research office to speed it up"
	else
		text = "Search the wings for food, medicine and beakers"
	end
	Story.objective = text
	Session.objectiveAll(text)
end

local function placeThing(props, spot, action, object, callback)
	spot.used = true
	props.CFrame = spot.cf * CFrame.new(0, 0.3, 0)
	props.CanCollide = false
	local part = Build.part(workspace, props)
	loose[part] = spot
	Survival.onPrompt(part, action, object, 0.4, function(rec)
		if loose[part] then
			loose[part] = nil
			spot.used = nil
			part:Destroy()
			callback(rec)
		end
	end)
	return part
end

local function placeDocuments()
	for index, doc in ipairs(Items.Documents) do
		local spot = Survival.freeSpot(function(room)
			return room.name ~= "Restricted lab"
		end)
		placeThing({
			Name = "Document",
			Size = Vector3.new(1.4, 0.1, 1.8),
			Color = Color3.fromRGB(236, 228, 200),
		}, spot, "Read", "Document", function(rec)
			docs[index] = true
			for _, other in ipairs(Session.online()) do
				Profile.document(other, index)
			end
			Net.fx(rec.player, { kind = "Document", title = doc.title, text = doc.text })
		end)
	end
end

local function placeKeys()
	-- One in each wing, a fifth anywhere, and the last in the restricted lab.
	for i = 1, Config.Keys do
		local spot = Survival.freeSpot(function(room)
			if i == Config.Keys then
				return room.name == "Restricted lab"
			end
			return room.name ~= "Restricted lab" and (i > 4 or room.zone == i)
		end)
		local part = placeThing({
			Name = "Key",
			Size = Vector3.new(0.5, 0.3, 1.4),
			Color = Color3.fromRGB(255, 200, 70),
			Material = Enum.Material.Neon,
		}, spot, "Take", "Gate key", function(rec)
			local keys = Session.State:GetAttribute("Keys") + 1
			Session.State:SetAttribute("Keys", keys)
			Net.notice(rec.player, "Key " .. string.format("%d", keys) .. " of 6", true)
			Enemies.noise(Session.body(rec).Position, 40)
			setObjective()
		end)
		Build.light(part, Color3.fromRGB(255, 200, 70), 0.8, 8)
	end
	Enemies.spawn("Brute", Facility.room("Restricted lab").centre)
end

-- A locked lab must never be a dead end, so there is always a keycard about.
local function ensureKeycard()
	if not Facility.Restricted.CanCollide then
		return
	end
	for _, rec in ipairs(Session.online()) do
		if Survival.has(rec, "Keycard") then
			return
		end
	end
	for _, entry in pairs(Survival.pickups()) do
		if entry.item.id == "Keycard" then
			return
		end
	end
	local spot = Survival.freeSpot(function(room)
		return room.zone == 3
	end)
	if spot then
		Survival.drop({ id = "Keycard" }, spot.cf, spot)
	end
end

local function startVote()
	local day = Session.State:GetAttribute("Day")
	if vote or lastVoteDay == day or Enemies.Chaos then
		return
	end
	lastVoteDay = day
	vote = { untilTime = os.clock() + 40, by = {} }
	Net.fxAll({
		kind = "Choice",
		id = "Route",
		title = "What do we do?",
		text = "Cut the power, find six keys and break out. Or hide, stay alive and wait for the voice on the radio.",
		options = { "Escape", "Wait for rescue" },
	})
end

local function countVote()
	if not vote then
		return
	end
	local escape, wait, voters = 0, 0, 0
	for _, rec in ipairs(Session.online()) do
		local choice = vote.by[rec.userId]
		voters = voters + (choice and 1 or 0)
		escape = escape + (choice == 1 and 1 or 0)
		wait = wait + (choice == 2 and 1 or 0)
	end
	if voters < #Session.online() and os.clock() < vote.untilTime then
		return
	end
	vote = nil
	if voters == 0 then
		return
	end
	local route = escape >= wait and "Escape" or "Rescue"
	Session.State:SetAttribute("Route", route)
	Net.fxAll({ kind = "Title", text = route == "Escape" and "ESCAPE" or "HOLD ON" })
	setObjective()
end

Actions.onRoute = function(rec, option)
	if vote then
		vote.by[rec.userId] = option
	end
end

local function connectConsoles()
	Security.eachPrompt("Power", function(rec)
		if Enemies.Chaos then
			Net.notice(rec.player, "It is already dead", false)
		elseif Session.State:GetAttribute("Route") ~= "Escape" then
			Net.notice(rec.player, "This would free everything in the capsules. Vote on it first.", false)
			startVote()
		else
			Security.shutDown()
			placeKeys()
			setObjective()
		end
	end)
	Security.eachPrompt("Gate", function(rec)
		if Session.State:GetAttribute("Keys") >= Config.Keys then
			finale = "Escape"
		else
			Net.notice(rec.player, "The gate needs six keys", false)
		end
	end)
	Security.eachPrompt("Radio", function(rec)
		local found = 0
		for _ in pairs(docs) do
			found = found + 1
		end
		if found <= sent then
			Net.notice(rec.player, "You have nothing new to send", false)
			return
		end
		local evidence = Session.State:GetAttribute("Evidence") + (found - sent) * Config.EvidencePerDocument
		sent = found
		Session.State:SetAttribute("Evidence", math.min(100, evidence))
		Net.fxAll({ kind = "Dialogue", speaker = "Detective", text = "Got it. This is exactly what I needed.", time = 5 })
		Enemies.noise(Session.body(rec).Position, 50)
	end)
end

local function startDay(day, again)
	Session.State:SetAttribute("Day", day)
	Net.fxAll({ kind = "Title", text = "DAY " .. string.format("%d", day) })
	local players = #Session.online()
	if not again then
		Casualty.wake(false)
		Survival.stock(day, players)
		Abilities.stock(day, players)
		Session.State:SetAttribute("Evidence", math.min(100, Session.State:GetAttribute("Evidence") + Config.EvidencePerDay))
		for _, rec in ipairs(Session.online()) do
			Profile.addStat(rec, "days", 1)
			if day >= 5 then
				Profile.award(rec, "Survivor")
			end
		end
		Net.fxAll({ kind = "Dialogue", speaker = day == 1 and "Unknown radio voice" or "Detective", text = Items.Radio[(day - 1) % #Items.Radio + 1], time = 8 })
	end
	ensureKeycard()
	Enemies.populate(day, players)
	if day >= Config.VoteDay and Session.State:GetAttribute("Route") == "" then
		startVote()
	end
	setObjective()
end

-- Returns the route whose finale begins.
local function survive()
	Session.setPhase("SURVIVE")
	Facility.setOpen(true)
	Casualty.enable(true)
	-- A moment to look around before anything can hurt them.
	for _, rec in ipairs(Session.online()) do
		rec.safeUntil = os.clock() + 15
	end
	placeDocuments()
	local day = 1
	local again = false
	while true do
		startDay(day, again)
		again = false
		local length = dayLength()
		local began = os.clock()
		local plan = Security.planDay(day, length)
		Session.State:SetAttribute("DayEndsAt", workspace:GetServerTimeNow() + length)
		repeat
			task.wait(0.25)
			countVote()
			Security.runPlan(plan, os.clock() - began)
			if finale then
				return finale
			end
			if Casualty.wiped() then
				Net.fxAll({ kind = "Title", text = "THE SHOW GOES ON" })
				fade(true, 3)
				Enemies.clear()
				Casualty.wake(true)
				fade(false, 2)
				Net.fxAll({ kind = "Dialogue", speaker = "The masked man", text = "No, no. That was not the ending I wanted. Again.", time = 6 })
				again = true
			end
		until again or os.clock() - began >= length
		if not again then
			local rescued = Session.State:GetAttribute("Route") ~= "Escape" and Session.State:GetAttribute("Evidence") >= 100
			if day >= Config.Days or rescued then
				return "Rescue"
			end
			day = day + 1
		end
	end
end

-- The finale ----------------------------------------------------------------

local function clearLoose()
	for part, spot in pairs(loose) do
		spot.used = nil
		part:Destroy()
	end
	loose = {}
	for part in pairs(Survival.pickups()) do
		Survival.clear(part)
	end
	Abilities.clear()
end

local function finaleScene(route)
	Session.State:SetAttribute("Route", route)
	vote = nil
	Enemies.clear()
	fade(true, 1.5)
	Session.setPhase("BOSS")
	World.setMood("Arena")
	Security.reset()
	Casualty.wake(false)
	local outcome
	repeat
		Enemies.clear()
		Enemies.Arena = true
		for _, rec in ipairs(Session.online()) do
			Survival.leaveHiding(rec)
			rec.cell, rec.resting = nil, false
			rec.stats.energy = 100
			local _, humanoid = Session.body(rec)
			if humanoid then
				humanoid.Health = 100
			end
			if not Survival.has(rec, "Bandage") then
				Survival.give(rec, { id = "Bandage" })
			end
			Session.move(rec, World.arenaSpawn(rec.slot), false)
		end
		Story.objective = route == "Escape" and "Stop the masked man, or stay alive until the gate opens"
			or "Stop the masked man, or hold on until the army arrives"
		Session.objectiveAll(Story.objective)
		fade(false, 1.5)
		outcome = Boss.fight(route)
		if outcome == "Wiped" then
			Net.fxAll({ kind = "Title", text = "ENCORE" })
			fade(true, 3)
			Casualty.wake(true)
		end
	until outcome ~= "Wiped"
	return outcome
end

local function ending(name)
	Casualty.enable(false)
	Session.setPhase("END")
	Story.objective = ""
	Session.objectiveAll("")
	Enemies.clear()
	for _, rec in ipairs(Session.online()) do
		Profile.ending(rec, name)
		local secret = Profile.get(rec).achievements.Archivist
		Net.fx(rec.player, {
			kind = "Ending",
			title = Items.Endings[name][1],
			text = Items.Endings[name][2],
			secret = secret and "One file was missing from the evidence room. It was Subject 0's. On the last page: 'There are other parks.'" or nil,
		})
		Profile.save(rec.userId)
	end
	task.wait(24)
end

local function resetGame()
	clearLoose()
	Security.reset()
	Facility.setOpen(false)
	Rooms.reset()
	docs, sent, vote, finale, lastVoteDay = {}, 0, nil, nil, 0
	for name, value in pairs({ Day = 0, Keys = 0, Evidence = 0, Route = "" }) do
		Session.State:SetAttribute(name, value)
	end
	skipping = false
	for userId, rec in pairs(Session.all()) do
		if rec.player then
			Session.resetBody(rec)
			rec.done = { Mind = false, Parkour = false, Strength = false }
			rec.reunited, rec.ready, rec.skip, rec.room = false, false, false, nil
			local _, humanoid = Session.body(rec)
			if humanoid then
				humanoid.Health = 100
			end
			Survival.sendBag(rec)
		else
			Session.all()[userId] = nil
		end
	end
	Session.setPhase("PARK")
	for _, rec in ipairs(Session.online()) do
		onJoin(rec)
		Session.publish(rec)
	end
	Net.fxAll({ kind = "Fade", dark = false, time = 2 })
end

-- One step of the living world. A fault in one system is reported and must
-- not stop the others.
local function simulate(dt)
	local days = Session.phase() == "SURVIVE" and dt / dayLength() or 0
	for _, step in ipairs({
		function()
			Survival.step(dt, days, Enemies.fear)
		end,
		Enemies.step,
		Security.step,
		Abilities.step,
		Casualty.step,
		Survival.publish,
	}) do
		local ok, message = xpcall(step, debug.traceback)
		if not ok then
			warn(message)
		end
	end
end

function Story.start()
	World.build()
	Facility.build()
	Profile.start()
	Survival.start()
	Security.start()
	Casualty.start()
	Actions.start()
	Rooms.start()
	preparePark()
	connectConsoles()
	Security.reset()
	Session.setPhase("PARK")
	-- A client asks for this once its screen is ready to show effects.
	Net.Ready.OnServerEvent:Connect(function(player)
		if not Net.allow(player, "ready", 2) then
			return
		end
		for name, on in pairs(fxNow) do
			if on then
				Net.fx(player, { kind = "Effect", name = name, on = true })
			end
		end
		local rec = Session.get(player)
		if rec then
			Survival.sendBag(rec)
			Profile.send(rec)
		end
	end)
	Session.onJoined = function(rec)
		task.spawn(Profile.load, rec)
	end
	Session.onLeave = function(rec)
		Casualty.left(rec)
		Profile.release(rec)
	end
	Session.start(onJoin)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			local now = os.clock()
			Rooms.step(now, now - last)
			last = now
		end
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.2)
			local now = os.clock()
			local phase = Session.phase()
			if phase == "SURVIVE" or phase == "BOSS" then
				simulate(now - last)
			end
			last = now
		end
	end)

	local from = RunService:IsStudio() and Config.StudioStart or "PARK"
	while true do
		if from == "PARK" then
			park()
			circus()
			van()
			rooms()
			reunion()
		else
			repeat
				task.wait(0.5)
			until #Session.active() > 0
			World.setMood("Dark")
			for _, rec in ipairs(Session.online()) do
				rec.reunited = true
				Session.move(rec, World.atriumSpawn(rec.slot), false)
			end
		end
		local route = "Escape"
		if from == "BOSS" then
			Casualty.enable(true)
		else
			route = survive()
		end
		from = "PARK"
		ending(route .. finaleScene(route))
		resetGame()
	end
end

return Story
