-- Plays ROUTE from the first day to its ending, then into a second game.
Config = require(SHARED.Config)
Config.DayLength = 24
Config.Days = ROUTE == "Escape" and 10 or 3
Config.SurviveBossTime = 40
begin(PLAYERS)

check(get("Day") == 1 and get("Power") and get("Route") == "", "wrong start")
for _, door in ipairs(World.WingDoors) do check(not door.CanCollide, "wings are still shut") end

-- Nothing in this test is about dying, so nobody gets hurt until the boss.
local guard = true
local realHurt = Session.hurt
Session.hurt = function(...)
	if guard then return false end
	return realHurt(...)
end

until_("the vote", 40, function() return sent("Choice") and sent("Choice").id == "Route" end)
check(get("Day") == Config.VoteDay, "vote on the wrong day")
local pick = ROUTE == "Escape" and 1 or 2
if PLAYERS > 1 then
	act(group[1], "chooseRoute", 7)
	act(group[1], "chooseRoute", "1")
	check(get("Route") == "", "a bad vote counted")
end
for _, p in ipairs(group) do act(p, "chooseRoute", pick) end
until_("the result", 5, function() return get("Route") == ROUTE end)

local ending
if ROUTE == "Escape" then
	local gate = Facility.Prompts.Gate
	use(group[1], gate)
	check(get("Phase") == "SURVIVE", "gate opened without keys")
	use(group[1], Facility.Prompts.Power)
	check(Enemies.Chaos and not get("Power"), "power is still on")
	for _, capsule in ipairs(Facility.Capsules) do check(not capsule.glass.CanCollide, "capsule still shut") end
	for i = 1, Config.Keys do
		local key
		for _, part in ipairs(workspace:GetChildren()) do
			if part.Name == "Key" then key = part end
		end
		check(key, "key " .. i .. " is missing")
		use(group[(i - 1) % PLAYERS + 1], key:FindFirstChildOfClass("ProximityPrompt"))
		check(get("Keys") == i, "key " .. i .. " not counted")
	end
	use(group[1], gate)
else
	-- Hand in every document found so far.
	local before = get("Evidence")
	for _, part in ipairs(workspace:GetChildren()) do
		if part.Name == "Document" then use(group[1], part:FindFirstChildOfClass("ProximityPrompt")) end
	end
	use(group[1], Facility.Prompts.Radio)
	check(get("Evidence") >= before + 12 * Config.EvidencePerDocument, "documents did not count")
	check(Profile.get(recs[1]).achievements.Archivist, "no archivist award")
end

until_("the boss", 60, function() return get("Phase") == "BOSS" end)
clean()
until_("the battle", 20, function() return get("BossName") ~= "" end)
check(#Survival.pickups() == 0 and Enemies.Arena, "arena not ready")
local function boss()
	for _, c in ipairs(Enemies.all()) do if c.onHit then return c end end
end
local function reset()
	for i, p in ipairs(group) do
		p.Character.Humanoid.Health = 100
		recs[i].stats.energy = 100
	end
end
guard = false

-- Beat the first form with real blows.
local grabbed
until_("the second form", 200, function()
	reset()
	local b = boss()
	for i, p in ipairs(group) do
		if p:GetAttribute("Held") then
			grabbed = true
			act(p, "struggle")
		elseif b and Session.canAct(recs[i]) then
			local at = b.root.CFrame.Position
			root(p).CFrame = CFrame.lookAt(at + Vector3.new(0, 0, 4), at)
			recs[i].usedDay, recs[i].active.Strength = {}, os.clock() + 5
			act(p, "strike")
		end
	end
	clean()
	return get("BossName"):match("UNDER")
end)
check(sent("Transform"), "no transformation")
if grabbed then
	for _, p in ipairs(group) do check(not p:GetAttribute("Held"), "still held") end
end

if PLAYERS == 1 then
	-- Win it.
	until_("victory", 300, function()
		reset()
		local b = boss()
		if b and Session.canAct(recs[1]) then
			local at = b.root.CFrame.Position
			root(group[1]).CFrame = CFrame.lookAt(at + Vector3.new(0, 0, 5), at)
			recs[1].active.Strength = os.clock() + 5
			act(group[1], "strike")
		end
		return get("Phase") == "END"
	end)
	ending = ROUTE .. "Fight"
else
	-- Outlast it, keeping away from him.
	if ROUTE == "Escape" then
		until_("the gate", 90, function() reset() return not World.ArenaGate.CanCollide end)
		advance(1)
		check(get("Phase") == "BOSS", "won without leaving")
		for i, p in ipairs(group) do
			if Session.canAct(recs[i]) then root(p).CFrame = World.ArenaFrame * CFrame.new(i * 3 - 6, 3, -76) end
		end
	end
	until_("the ending", 120, function() reset() return get("Phase") == "END" end)
	ending = ROUTE == "Escape" and "EscapeRun" or "RescueHeld"
end
clean()
advance(1)
check(sent("Ending").title == Items.Endings[ending][1], "wrong ending: " .. sent("Ending").title)
local save = STORE.player_1
check(save.data.endings[ending] and save.data.achievements[ending], "ending was not saved")
check(save.data.stats.runs == 1, "run was not counted")

-- And round again.
until_("a new game", 40, function() return get("Phase") == "PARK" end)
advance(1)
check(get("Day") == 0 and get("Keys") == 0 and get("Route") == "" and #Enemies.all() == 0, "state left over")
for _, r in ipairs(recs) do check(#r.bag == 0 and #r.abilities == 0 and not r.reunited, "player not reset") end
for _, door in ipairs(World.WingDoors) do check(door.CanCollide, "wings left open") end
toDayOne()
check(get("Day") == 1, "second game did not start")
advance(5)
clean()
