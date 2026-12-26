-- Each survival system on its own: saves, bag, food, poison, abilities, dying
-- and creatures.
Config = require(SHARED.Config)
Config.DayLength = 100000
-- Shorter waits. The order of events is under test, not their length.
Config.DownTime, Config.BodyTime, Config.InfectedTime, Config.RestTime = 8, 10, 8, 5
-- A save that another server has open, and one from an older version.
STORE.player_2 = { data = { endings = {} }, lock = { server = "elsewhere", time = os.time() } }
STORE.player_1 = { data = { achievements = { Survivor = true } } }
begin(3)
local a, b, c = group[1], group[2], group[3]
local A, B, C = recs[1], recs[2], recs[3]

paced()

-- Saves
check(Profile.get(A).achievements.Survivor and Profile.get(A).stats.kills == 0, "old save not brought up to date")
act(a, "lamp", "Ice")
check(a:GetAttribute("Light") == "Ice", "earned light refused")
advance(0.5)
act(a, "lamp", "Gold")
check(a:GetAttribute("Light") == "Ice", "unearned light allowed")
task.spawn(Profile.save, 2)
advance(1)
check(STORE.player_2.lock.server == "elsewhere", "wrote over another server's save")
STORE_DOWN = true
task.spawn(Profile.save, 1)
advance(10)
STORE_DOWN = false
clean()

quiet()
-- Every room and desk can be walked to from the atrium, and every loop closes.
for i in ipairs(Facility.Nodes) do check(Facility.route(Facility.Hub[1], i), "waypoint " .. i .. " is cut off") end
for i, n in ipairs(Facility.Nodes) do
	check(solidAt(n.position, true), "no floor at waypoint " .. i)
	check(not solidAt(n.position), "waypoint " .. i .. " is inside something")
	for _, j in ipairs(n.links) do
		local gap = Facility.Nodes[j].position - n.position
		local hit = workspace:Raycast(n.position, gap, Facility.Solid)
		check(not hit or hit.Instance == Facility.Restricted, "wall between waypoints " .. i .. " and " .. j)
	end
end
for _, locker in ipairs(Facility.Lockers) do check(not solidAt(locker.out.Position), "locker opens into something") end
check(not solidAt(Facility.CellSpawn.Position) and not solidAt(Facility.CellOut.Position), "cell spawn is blocked")

-- Picking up, using, dropping and crafting
quiet()
local part = Survival.drop({ id = "Bandage" }, root(a).CFrame)
root(b).CFrame = CFrame.new(0, 3, 0)
press(part:FindFirstChildOfClass("ProximityPrompt"), b)
check(not Survival.has(B, "Bandage"), "took something from far away")
use(a, part:FindFirstChildOfClass("ProximityPrompt"))
check(Survival.has(A, "Bandage"), "could not pick up")
act(a, "use", 1)
check(#A.bag == 1, "bandage wasted at full health")
a.Character.Humanoid.Health = 50
advance(0.2)
for _, junk in ipairs({ 0, 1.5, -1, 99, "1", {}, 0 / 0, math.huge }) do act(a, "use", junk) end
act(a, "use")
check(#A.bag == 1, "junk input used something")
act(a, "use", 1)
check(#A.bag == 0 and health(a) >= 90, "bandage did not heal")
A.bag = { { id = "Chemicals" }, { id = "Water" } }
act(a, "craft", 2)
check(#A.bag == 2, "crafted without the parts")
table.insert(A.bag, { id = "Chemicals" })
advance(0.2)
act(a, "craft", 2)
check(#A.bag == 1 and Survival.has(A, "Antidote"), "antidote not made")
for number, recipe in ipairs(Items.Recipes) do
	A.bag = {}
	for _, id in ipairs(recipe.from) do table.insert(A.bag, { id = id }) end
	advance(0.2)
	act(a, "craft", number)
	check(#A.bag == 1 and A.bag[1].id == recipe.makes, "recipe " .. number .. " failed")
end
A.bag = {}
for _ = 1, Config.BagSize do Survival.give(A, { id = "Scrap" }) end
check(not Survival.give(A, { id = "Scrap" }), "bag has no bottom")
advance(0.2)
act(a, "drop", 1)
check(#A.bag == Config.BagSize - 1, "did not drop")
A.bag = {}

-- Poison: a secret, one spread, then a cure
A.bag = { { id = "Meal", bad = true }, { id = "Bar" }, { id = "Bar" }, { id = "Antidote" } }
advance(0.2)
act(a, "use", 1)
check(A.stats.poison and select(2, sent("Choice")) == a, "not poisoned, or not only this player was told")
act(a, "choosePoison", 2)
advance(0.4)
check(a:GetAttribute("Poisoned") == false, "the secret got out")
act(a, "taint", 1)
check(A.bag[1].bad, "could not taint")
advance(0.2)
act(a, "taint", 2)
check(not A.bag[2].bad, "tainted twice")
local before = health(a)
advance(8)
check(health(a) < before, "poison does nothing")
act(a, "use", 3)
check(not A.stats.poison, "antidote failed")

-- Abilities
A.bag, A.stats = {}, Rules.newStats()
Abilities.learn(A, "Forcefield")
Abilities.learn(A, "Speed")
act(a, "ability", 1)
check(not Session.hurt(A, 50, {}), "forcefield let a blow through")
advance(12)
check(Session.hurt(A, 5, {}), "forcefield never ends")
local energy = A.stats.energy
act(a, "ability", 1)
check((A.active.Forcefield or 0) < os.clock(), "forcefield twice in a day")
act(a, "ability", 2)
advance(0.4)
check(a.Character.Humanoid.WalkSpeed > 40, "speed is not fast")
Abilities.learn(A, "Strength")
check(#A.abilities == 2 and A.abilities[1].id == "Speed", "a third ability should push out the first")
A.bag = { { id = "Serum" } }
act(a, "use", 1)
check(A.abilities[1].level == 2 or A.abilities[2].level == 2, "serum did nothing")
A.stats.strain, A.stats.energy = 99, 100
act(a, "ability", 2)
check(A.overstrained, "no price for pushing too hard")
A.overstrained, A.stats = false, Rules.newStats()
act(a, "adrenaline")
check(not A.adrenalineUntil, "adrenaline without stress")
A.stats.stress = 90
advance(0.2)
act(a, "adrenaline")
check(A.adrenalineUntil, "no adrenaline")
advance(Config.AdrenalineTime + 1)
check(A.exhaustedUntil > os.clock(), "no exhaustion after adrenaline")

-- Hiding and sleeping
quiet()
A.stats, A.exhaustedUntil = Rules.newStats(), nil
use(a, Facility.Lockers[1].prompt)
check(a:GetAttribute("Hidden") and root(a).Anchored, "not hidden")
act(a, "leave")
check(not a:GetAttribute("Hidden") and not root(a).Anchored, "stuck in the locker")
A.stats.awake = 2.5
advance(0.4)
check(a:GetAttribute("Dread") > 0, "no hallucinations when exhausted")
local bed = Facility.Beds[1]:FindFirstChildOfClass("ProximityPrompt")
use(a, bed)
advance(Config.RestTime + 1)
check(A.stats.awake < 0.1, "sleep did not help")

-- A creature finds its way from a far corner to a noise, and attacks.
quiet()
local far = Facility.room("Chapel")
local z = Enemies.spawn("Zombie", far.frame * Vector3.new(16, 3, 12))
local kitchen = Facility.room("Kitchen")
root(a).CFrame = CFrame.new(kitchen.centre)
root(b).CFrame, root(c).CFrame = World.ParkSpawn, World.ParkSpawn
Enemies.noise(kitchen.centre, 900)
local cut
until_("the creature arrives", 90, function()
	A.hurtUntil = 0
	a.Character.Humanoid.Health = math.max(health(a), 60)
	if (z.root.CFrame.Position - kitchen.centre).Magnitude < 30 then cut = true end
	return cut and sent("Hurt")
end)
-- And can be beaten.
until_("beating it", 30, function()
	a.Character.Humanoid.Health = 100
	A.stats.energy = 100
	local at = z.root.CFrame.Position
	if not z.gone then
		root(a).CFrame = CFrame.lookAt(at + Vector3.new(0, 0, 4), at)
		act(a, "strike")
	end
	return z.gone
end)
check(Profile.get(A).achievements.FirstBlood, "no award for the kill")

-- Hiding works against something that cannot see you.
quiet()
local spot = Facility.Lockers[2]
use(a, spot.prompt)
local blind = Enemies.spawn("Zombie", spot.out.Position)
advance(2)
check(blind.state ~= "chase", "saw through a locker")
act(a, "leave")
until_("it notices", 5, function()
	-- Step out right in front of it.
	if blind.state ~= "chase" then root(a).CFrame = blind.root.CFrame * CFrame.new(0, 0, -5) end
	return blind.state == "chase"
end)

-- Guards capture instead of killing
quiet()
Enemies.clear()
Session.hurt(A, 500, { kind = "Guard", captures = true })
check(A.cell and not A.downed, "guard killed instead of capturing")
advance(0.5)
press(Facility.Prompts.Cell, a)
advance(0.5)
check(not A.cell, "could not force the lock")

-- Going down and being helped up
quiet()
advance(4)
Session.hurt(A, 500, {})
check(A.downed and root(a).Anchored, "not down")
act(a, "strike")
root(b).CFrame = root(a).CFrame
press(A.prompt, a)
check(A.downed, "helped themselves up")
press(A.prompt, b)
check(not A.downed and health(a) > 1, "help did not work")

-- Dying, and the syringe
quiet()
advance(4)
A.bag = { { id = "Pills" } }
Session.hurt(A, 500, {})
advance(Config.DownTime + 1)
check(A.dead and #A.bag == 0, "did not die, or kept the bag")
root(b).CFrame = root(a).CFrame
press(A.prompt, b)
check(A.dead, "revived without a syringe")
B.bag = { { id = "Syringe" } }
press(A.prompt, b)
check(not A.dead and #B.bag == 0 and Profile.get(B).achievements.Doctor, "syringe failed")

-- Turning
quiet()
advance(4)
A.abilities = { { id = "Strength", level = 1 } }
Session.hurt(A, 500, {})
advance(Config.DownTime + Config.BodyTime + 2)
check(A.turned and not root(a).Anchored, "did not turn")
quiet()
root(b).CFrame = CFrame.lookAt(root(a).CFrame.Position + Vector3.new(0, 0, -4), root(a).CFrame.Position)
root(a).CFrame = CFrame.lookAt(root(a).CFrame.Position, root(b).CFrame.Position)
act(a, "strike")
check(health(b) < 100, "the turned cannot attack")
advance(Config.InfectedTime)
local turned
for _, e in ipairs(Enemies.all()) do if e.kind == "Turned" then turned = e end end
check(turned and turned.ability == "Strength" and turned.damage > 20 and A.dead, "nothing took over the body")
Casualty.wake(false)
advance(0.5)
check(not A.dead and World.inAtrium(root(a).CFrame.Position), "did not wake at dawn")

-- Resetting the character is not an escape
quiet()
a.Character.Humanoid.Health = 0
respawn(a)
advance(0.5)
check(A.dead and root(a).Anchored, "a reset got out of dying")
Casualty.wake(false)

-- Leaving while down, and coming back
quiet()
advance(6)
Session.hurt(C, 500, {})
leave(c)
advance(1)
c = join("P3", 3)
group[3] = c
advance(1)
check(C.dead and root(c).Anchored, "rejoined on their feet")
Casualty.wake(false)

clean()
