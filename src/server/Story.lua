-- Runs the session from the park gates to the ten-day countdown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)
local Rooms = require(script.Parent.Rooms)
local Session = require(script.Parent.Session)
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
	elseif phase == "REUNION" or phase == "SURVIVE" or phase == "END" then
		rec.reunited = true
		rec.objective = Story.objective or ""
		Session.move(rec, World.atriumSpawn(rec.slot), false)
	else
		rec.objective = "Find the masked man at the circus tent"
		Session.move(rec, World.ParkSpawn * CFrame.new(rec.slot * 3 - 7.5, 0, 0), false)
	end
end

local function park()
	Session.setPhase("PARK")
	local deadline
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
		if not deadline then
			deadline = os.clock() + Config.GatherTimeout
			Net.fxAll({
				kind = "Dialogue",
				speaker = "The masked man",
				text = "Come in, come in. The front row is reserved for you.",
				time = 5,
			})
		end
	end)
	while true do
		task.wait(0.2)
		if deadline and #Session.online() > 0 then
			local allReady = everyone(function(rec)
				return rec.ready
			end)
			if allReady or os.clock() >= deadline then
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
end

local function survive()
	local length = RunService:IsStudio() and Config.StudioDayLength or Config.DayLength
	Session.setPhase("SURVIVE")
	Story.objective = "Survive until rescue arrives"
	Session.objectiveAll(Story.objective)
	for day = 1, Config.Days do
		local finish = os.clock() + length
		Session.State:SetAttribute("DayEndsAt", workspace:GetServerTimeNow() + length)
		Session.State:SetAttribute("Day", day)
		Net.fxAll({ kind = "Title", text = "DAY " .. string.format("%d", day) })
		while os.clock() < finish do
			task.wait(0.25)
			World.AlarmLight.Brightness = 1 + math.sin(os.clock() * 3)
		end
	end
	Session.setPhase("END")
	Story.objective = "Day ten is over. More of the story is coming."
	Session.objectiveAll(Story.objective)
	Net.fxAll({ kind = "Title", text = "TO BE CONTINUED" })
end

function Story.start()
	World.build()
	Rooms.start()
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
	end)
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

	park()
	circus()
	van()
	rooms()
	reunion()
	survive()
end

return Story
