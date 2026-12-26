-- Events, cameras, doors, the client's own controls, and losing everyone.
Config = require(SHARED.Config)
Config.DayLength = 100000
begin(3)
local a, b, c = group[1], group[2], group[3]
local A, B, C = recs[1], recs[2], recs[3]
paced()

-- Everything the building does
quiet()
Security.event("PowerCut")
check(not get("Power"), "power stayed on")
advance(26)
check(get("Power"), "power never came back")
Security.event("Lockdown")
check(Facility.Entrances[1].part.CanCollide, "shutters stayed open")
advance(26)
check(not Facility.Entrances[1].part.CanCollide, "shutters stuck")
for _, name in ipairs({ "Breach", "PatrolChange", "BadFood", "Accident", "Ambush" }) do
	Security.event(name)
	advance(1)
end
Security.maskedHunt(5)
advance(6)
for _, e in ipairs(Enemies.all()) do check(e.kind ~= "Masked", "he never left") end
advance(30)
clean()

-- Cameras see, and can be looped
Casualty.wake(true)
quiet()
local camera = Facility.Cameras[1]
root(a).CFrame = camera.frame * CFrame.new(0, -8, 25)
until_("the camera sees", 15, function() return get("Alarm") end)
quiet()
A.stats = Rules.newStats()
until_("the alarm ends", 40, function() return not get("Alarm") end)
use(a, Facility.Prompts.Cameras)
Enemies.clear()
root(a).CFrame = camera.frame * CFrame.new(0, -8, 25)
advance(12)
check(not get("Alarm"), "a looped camera saw something")

-- The restricted door
quiet()
advance(1)
use(a, Facility.Prompts.Restricted)
check(Facility.Restricted.CanCollide, "door opened for nothing")
A.bag = { { id = "Keycard" } }
use(a, Facility.Prompts.Restricted)
check(not Facility.Restricted.CanCollide, "keycard refused")

-- Decoys pull creatures away
Survival.Uses.decoy(A)
advance(9)

-- The client's own controls, windows and drawing
local input = game:GetService("UserInputService")
for _, key in ipairs({ "F", "LeftShift", "C", "One", "Two", "Q", "B", "K" }) do
	input.InputBegan:Fire({ KeyCode = Enum.KeyCode[key], UserInputType = Enum.UserInputType.Keyboard }, false)
	advance(0.3)
	input.InputEnded:Fire({ KeyCode = Enum.KeyCode[key], UserInputType = Enum.UserInputType.Keyboard }, false)
end
A.bag = { { id = "Meal", bad = true, known = true }, { id = "Crowbar" } }
A.secret = true
Survival.sendBag(A)
for _, d in ipairs(a.PlayerGui:GetDescendants()) do
	if d.ClassName == "TextButton" and (d.Text == "Craft" or d.Text == "Records" or d.Text == "Bag") then
		d.Activated:Fire()
		advance(0.2)
	end
end
A.stats.awake, A.stats.stress = 3, 80
Enemies.spawn("Zombie", root(a).CFrame.Position + Vector3.new(30, 0, 0))
for _ = 1, 30 do
	A.stats.stress, a.Character.Humanoid.Health, A.hurtUntil = 80, 100, os.clock() + 2
	advance(1)
	game:GetService("RunService").RenderStepped:Fire(0.03)
	for _, f in ipairs(RENDER) do f() end
	clean()
end
input.JumpRequest:Fire()

-- Everyone lost: the day starts again rather than ending the game.
quiet()
advance(6)
for _, r in ipairs(recs) do Session.hurt(r, 500, {}) end
until_("a fresh start", 200, function() return Session.canAct(A) and Session.canAct(B) and Session.canAct(C) end)
check(get("Phase") == "SURVIVE" and get("Day") == 1, "day did not restart")

-- Closing the server saves everyone and lets go of the save.
task.spawn(CLOSE)
advance(2)
check(STORE.player_1 and not STORE.player_1.lock, "save still locked after shutdown")
clean()
