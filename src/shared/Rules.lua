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

return Rules
