-- Shared by the survival tests: starts a game and skips to the first day.
math.randomseed(SEED)
Players = game:GetService("Players")
Config = require(SHARED.Config)
Items = require(SHARED.Items)
Rules = require(SHARED.Rules)

function check(ok, why)
	if not ok then error(why, 2) end
end
function clean()
	if ERRORS[1] then error(ERRORS[1], 2) end
end
function until_(what, limit, test)
	for _ = 1, limit * 5 do
		if test() then return end
		advance(0.2)
	end
	error("Timed out: " .. what, 2)
end
function root(p) return p.Character.HumanoidRootPart end
function health(p) return p.Character.Humanoid.Health end
function get(name) return state:GetAttribute(name) end
function act(p, name, value) remotes.Act.OnServerEvent:Fire(p, name, value) end
function stand(p, part) root(p).CFrame = CFrame.new(part.CFrame.Position + Vector3.new(0, 0.5, 2)) end
-- Walks up to something and holds its prompt.
function use(p, prompt)
	stand(p, prompt.Parent)
	press(prompt, p)
	advance(math.max(0.6, prompt.HoldDuration))
end
function sent(kind, from)
	for i = #FX, from or 1, -1 do
		if FX[i].fx.kind == kind then return FX[i].fx, FX[i].player end
	end
end

function begin(count)
	runScript(SERVER)
	clean()
	state = game:GetService("ReplicatedStorage").GameState
	remotes = game:GetService("ReplicatedStorage").Remotes
	for _, name in ipairs({ "Session", "Survival", "Enemies", "Security", "Casualty", "Abilities", "Boss", "Facility", "Profile", "World" }) do
		_G[name] = require(SERVER[name])
	end
	group, recs = {}, {}
	for i = 1, count do
		group[i] = join("P" .. i, i)
		if i == 1 then
			setLocal(group[1])
			runScript(CLIENT)
		end
	end
	advance(1)
	clean()
	toDayOne()
end

function toDayOne()
	check(get("Phase") == "PARK", "not in the park")
	for i, p in ipairs(group) do
		recs[i] = Session.get(p)
		root(p).CFrame = CFrame.new(0, 3, -44)
		press(World.HostPrompt, p)
	end
	until_("circus", 10, function() return get("Phase") == "CIRCUS" end)
	for _, p in ipairs(group) do remotes.Skip.OnServerEvent:Fire(p) end
	until_("rooms", 15, function() return get("Phase") == "ROOMS" end)
	-- The rooms have their own test, so step straight out of them.
	for i, p in ipairs(group) do
		recs[i].done = { Mind = true, Parkour = true, Strength = true }
		root(p).CFrame = World.atriumSpawn(i)
	end
	until_("day one", 40, function() return get("Phase") == "SURVIVE" end)
	advance(0.5)
	clean()
end

function paced()
	-- Paced like a person, since the server refuses anything faster.
	local send = act
	function act(...)
		send(...)
		advance(0.35)
	end
end

-- Clears the building and puts everyone back in the atrium, unhurt.
function quiet()
	Enemies.clear()
	for i, r in ipairs(recs) do
		r.hurtUntil, r.safeUntil, r.noise = 0, 0, 0
		if Session.canAct(r) then
			group[i].Character.Humanoid.Health = 100
			root(group[i]).CFrame = World.atriumSpawn(i)
		end
	end
	advance(0.4)
end
