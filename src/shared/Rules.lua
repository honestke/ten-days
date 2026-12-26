-- Pure game rules with no engine calls, so they can be tested on their own.
-- `rng(a, b)` returns a whole number between a and b.
local Rules = {}

local COLOURS = { "RED", "BLUE", "GREEN", "YELLOW" }
local WORDS = { "SUBJECT", "BEAKER", "ESCAPE", "MASKED", "SERUM", "CIRCUS" }

function Rules.shuffle(list, rng)
	local out = {}
	for i, v in ipairs(list) do
		out[i] = v
	end
	for i = #out, 2, -1 do
		local j = rng(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

function Rules.normalise(answer)
	return (string.gsub(string.upper(answer), "[^%w]", ""))
end

-- Keypad: four coloured notes each hide a digit, a poster gives the order.
function Rules.makeCode(rng)
	local order = Rules.shuffle(COLOURS, rng)
	local digits, code = {}, ""
	for _, colour in ipairs(order) do
		local digit = rng(0, 9)
		digits[colour] = digit
		code = code .. string.format("%d", digit)
	end
	return { order = order, digits = digits, answer = code }
end

-- Breakers: each switch flips itself and its neighbours. Light all five.
function Rules.pressSwitch(state, index)
	for i = index - 1, index + 1 do
		if state[i] ~= nil then
			state[i] = not state[i]
		end
	end
end

function Rules.allOn(state)
	for _, on in ipairs(state) do
		if not on then
			return false
		end
	end
	return true
end

-- Starts solved and is scrambled by real presses, so it can always be solved.
function Rules.makeSwitches(rng)
	local state = { true, true, true, true, true }
	local picks = Rules.shuffle({ 1, 2, 3, 4, 5 }, rng)
	for i = 1, rng(2, 3) do
		Rules.pressSwitch(state, picks[i])
	end
	return state
end

-- Terminal: a word with every letter moved forward in the alphabet.
function Rules.shiftWord(word, shift)
	return (string.gsub(word, "%u", function(c)
		return string.char((string.byte(c) - 65 + shift) % 26 + 65)
	end))
end

function Rules.makeCipher(rng)
	local word = WORDS[rng(1, #WORDS)]
	local shift = rng(1, 4)
	return { answer = word, shift = shift, cipher = Rules.shiftWord(word, shift) }
end

-- Which of the lockers hold the three fuses.
function Rules.makeFuses(rng, lockers)
	local numbers, hidden = {}, {}
	for i = 1, lockers do
		numbers[i] = i
	end
	local picks = Rules.shuffle(numbers, rng)
	for i = 1, 3 do
		hidden[picks[i]] = true
	end
	return hidden
end

function Rules.jetActive(now, offset)
	return (now + offset) % 3.4 < 1.3
end

-- Parkour sections. The pit runs from z = 42 to z = 84 in room space.
-- Platforms: x, top height, z, width, depth.
Rules.PitStart = 42
Rules.PitEnd = 84
Rules.Courses = {
	{
		name = "Platforms",
		platforms = {
			{ -3, 0, 49, 5, 5 },
			{ 3, 2, 59, 5, 5 },
			{ -2, 3, 69, 5, 5 },
			{ 0, 1, 79, 5, 5 },
		},
		jets = {},
	},
	{
		name = "Unstable bridge",
		collapsing = true,
		platforms = {
			{ 0, 0, 46, 6, 4 },
			{ 1, 0, 52, 6, 4 },
			{ -1, 1, 58, 6, 4 },
			{ 1, 1, 64, 6, 4 },
			{ -1, 0, 70, 6, 4 },
			{ 0, 0, 76, 6, 4 },
			{ 0, 0, 81, 6, 4 },
		},
		jets = {},
	},
	{
		name = "Climb",
		platforms = {
			{ 0, 0, 48, 6, 6 },
			{ 0, 10, 60, 8, 8, climb = true },
			{ -5, 6, 71, 6, 6 },
			{ 3, 2, 80, 5, 5 },
		},
		jets = { { 0, 10, 60, 0 } },
	},
	{
		name = "Ventilation duct",
		duct = true,
		platforms = {
			{ 0, 0, 48, 12, 12 },
			{ 0, 0, 63, 12, 10 },
			{ 0, 0, 78, 12, 12 },
		},
		jets = { { 0, 0, 49, 0 }, { 0, 0, 64, 1.1 }, { 0, 0, 79, 2.2 } },
	},
}

-- Survival -----------------------------------------------------------------

function Rules.newStats()
	return { hunger = 100, awake = 0, stress = 0, energy = 100, strain = 0, poison = false }
end

function Rules.sleepLeft(stats, sleepDays)
	return math.max(0, 100 * (1 - stats.awake / sleepDays))
end

-- The most energy a body in this state can hold.
function Rules.energyCap(stats, sleepLeft)
	local cap = 100
	if stats.hunger < 40 then
		cap = cap - (40 - stats.hunger) * 1.2
	end
	if sleepLeft < 30 then
		cap = cap - (30 - sleepLeft)
	end
	if stats.poison then
		cap = cap - 30
	end
	return math.max(10, cap)
end

function Rules.canSprint(stats)
	return stats.hunger > 0 and stats.energy > 3 and not stats.exhausted
end

-- 0 means a clear head. 1 means nothing you see can be trusted.
function Rules.hallucination(awake, after)
	return math.max(0, math.min(1, awake - after))
end

-- One step of time. `days` is dt in in-game days, `seconds` in real ones.
function Rules.tickNeeds(stats, config, days, seconds, doing)
	stats.hunger = math.max(0, stats.hunger - 100 * days / config.HungerDays * doing.drain)
	stats.awake = stats.awake + days * doing.drain
	stats.strain = math.max(0, stats.strain - 0.6 * seconds)
	stats.stress = math.max(0, math.min(100, stats.stress + (doing.fear > 0 and doing.fear * 5 or -1.2) * seconds))
	if doing.sprinting then
		stats.energy = stats.energy - config.SprintCost * seconds
	elseif not stats.exhausted then
		stats.energy = stats.energy + config.EnergyRegen * seconds
	end
	local cap = Rules.energyCap(stats, Rules.sleepLeft(stats, config.SleepDays))
	stats.energy = math.max(0, math.min(cap, stats.energy))
end

-- Only one spread per poisoning, and never more than half the group at once.
function Rules.canSpread(alreadySpread, poisonedCount, groupSize)
	return not alreadySpread and groupSize > 1 and poisonedCount <= math.floor(groupSize / 2)
end

-- Creatures ----------------------------------------------------------------

Rules.Creatures = {
	Zombie = { health = 60, speed = 11, damage = 12, sight = 26, hearing = 1 },
	Brute = { health = 170, speed = 10, damage = 26, sight = 40, hearing = 0.7, scale = 1.35 },
	-- Blind, but it hears a pin drop.
	Stalker = { health = 50, speed = 21, damage = 12, sight = 0, hearing = 2 },
	-- Weak. Its scream brings everything else.
	Screamer = { health = 40, speed = 13, damage = 6, sight = 45, hearing = 1, screams = true },
	Turned = { health = 90, speed = 14, damage = 14, sight = 34, hearing = 1.2 },
	Guard = { health = 80, speed = 15, damage = 16, sight = 50, hearing = 0.8, staff = true, captures = true },
	Scientist = { health = 40, speed = 13, damage = 5, sight = 45, hearing = 0.8, staff = true, alarms = true },
	Masked = { health = math.huge, speed = 14, damage = 24, sight = 60, hearing = 1.3, staff = true, captures = true },
	-- The two boss forms. Boss.lua keeps their health.
	Unmasked = { health = math.huge, speed = 14, damage = 18, sight = 0, hearing = 0, scale = 1.5 },
	Monster = { health = math.huge, speed = 13, damage = 26, sight = 0, hearing = 0, scale = 3.2 },
}

-- How far away a player's movement can be heard.
function Rules.noise(speed, crouching)
	if speed < 1 then
		return 0
	elseif crouching then
		return 6
	elseif speed > 18 then
		return 48
	end
	return 20
end

-- `target`: distance, noise, visible (clear line), ahead (in front), hidden.
function Rules.senses(kind, target, powerOn)
	if target.hidden then
		return false
	end
	if target.distance <= target.noise * kind.hearing then
		return true
	end
	local sight = powerOn and kind.sight or kind.sight * 0.55
	return target.visible and target.ahead and target.distance <= sight
end

-- How many creatures of each kind roam on a given day. Staff start their
-- patrols on day two, so the first day is for finding your feet.
function Rules.population(day, players, scale)
	local n = (1 + (players - 1) * 0.55) * scale
	local function count(base, perDay, from)
		return day < from and 0 or math.max(1, math.floor((base + (day - from) * perDay) * n + 0.5))
	end
	return {
		Zombie = count(3, 0.4, 1),
		Stalker = count(1, 0.15, 2),
		Screamer = count(1, 0.1, 3),
		Brute = count(1, 0.15, 4),
		Guard = count(2, 0.1, 2),
		Scientist = count(1, 0.1, 2),
	}
end

-- Shortest route through a graph of { links = { index, ... } } nodes.
function Rules.route(nodes, from, to)
	if from == to then
		return { to }
	end
	local cameFrom, queue, head = { [from] = from }, { from }, 1
	while queue[head] do
		local here = queue[head]
		head = head + 1
		for _, link in ipairs(nodes[here].links) do
			if not cameFrom[link] then
				cameFrom[link] = here
				if link == to then
					local path = { to }
					while path[1] ~= from do
						table.insert(path, 1, cameFrom[path[1]])
					end
					return path
				end
				table.insert(queue, link)
			end
		end
	end
	return nil
end

-- Weighted draw from { name = weight }.
function Rules.draw(weights, rng)
	local names, total = {}, 0
	for name, weight in pairs(weights) do
		table.insert(names, name)
		total = total + weight
	end
	table.sort(names)
	local pick = rng(1, total)
	for _, name in ipairs(names) do
		pick = pick - weights[name]
		if pick <= 0 then
			return name
		end
	end
end

return Rules
