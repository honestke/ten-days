local Rules = require(SHARED.Rules)
local rng = math.random

for _ = 1, 500 do
	local code = Rules.makeCode(rng)
	assert(code.answer:match("^%d%d%d%d$"), "bad code " .. code.answer)
	local read = ""
	for _, colour in ipairs(code.order) do read = read .. string.format("%d", code.digits[colour]) end
	assert(read == code.answer)

	local state = Rules.makeSwitches(rng)
	assert(not Rules.allOn(state), "breakers start solved")
	local solved = false
	for mask = 0, 31 do
		local try = { table.unpack(state) }
		for i = 1, 5 do if (mask >> (i - 1)) & 1 == 1 then Rules.pressSwitch(try, i) end end
		solved = solved or Rules.allOn(try)
	end
	assert(solved, "breakers cannot be solved")

	local cipher = Rules.makeCipher(rng)
	assert(cipher.cipher ~= cipher.answer)
	assert(Rules.shiftWord(cipher.cipher, 26 - cipher.shift) == cipher.answer)
	assert(#cipher.answer <= require(SHARED.Config).MaxAnswerLength)

	local n = 0
	for i in pairs(Rules.makeFuses(rng, 8)) do n = n + 1 assert(i >= 1 and i <= 8) end
	assert(n == 3)
end
assert(Rules.normalise(" es-cape ") == "ESCAPE")

-- Every jump must be possible at normal walking speed and jump height.
local function gap(aMin, aMax, bMin, bMax) return math.max(0, bMin - aMax, aMin - bMax) end
for _, course in ipairs(Rules.Courses) do
	local prev = { 0, 0, 39, 36, 6 }
	local stops = { table.unpack(course.platforms) }
	table.insert(stops, { 0, 0, 87, 36, 6 })
	for i, p in ipairs(stops) do
		local dx = gap(prev[1] - prev[4] / 2, prev[1] + prev[4] / 2, p[1] - p[4] / 2, p[1] + p[4] / 2)
		local dz = gap(prev[3] - prev[5] / 2, prev[3] + prev[5] / 2, p[3] - p[5] / 2, p[3] + p[5] / 2)
		local where = course.name .. " jump " .. i
		assert(math.sqrt(dx * dx + dz * dz) <= 6, where .. " is too long")
		assert(p.climb or p[2] - prev[2] <= 4, where .. " is too high")
		prev = p
	end
end
