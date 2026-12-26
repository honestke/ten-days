-- Everything a player can ask to do from the keyboard or screen. Each request
-- is checked for shape, rate and whether that player may act at all.
local Boss = require(script.Parent.Boss)
local Abilities = require(script.Parent.Abilities)
local Enemies = require(script.Parent.Enemies)
local Net = require(script.Parent.Net)
local Profile = require(script.Parent.Profile)
local Session = require(script.Parent.Session)
local Survival = require(script.Parent.Survival)

local Actions = { onRoute = nil }

local RATES = { sprint = 0.05, crouch = 0.05, strike = 0.3, struggle = 0.08, light = 0.2 }

-- `n` is a whole number from 1 to 20, or nil.
local ACT = {
	sprint = function(rec, _, on)
		rec.sprint = on
	end,
	crouch = function(rec, _, on)
		rec.crouch = on
	end,
	light = function(rec, _, on)
		rec.light = on and rec.torch > 0
	end,
	strike = Enemies.strike,
	struggle = Boss.struggle,
	leave = Survival.leaveHiding,
	use = Survival.use,
	drop = Survival.discard,
	taint = Survival.taint,
	craft = Survival.craft,
	ability = Abilities.activate,
	adrenaline = Abilities.adrenaline,
}
local NEEDS_NUMBER = { use = true, drop = true, taint = true, craft = true, ability = true }

function Actions.start()
	Net.Act.OnServerEvent:Connect(function(player, name, value)
		local rec = Session.get(player)
		if not rec or type(name) ~= "string" then
			return
		end
		local phase = Session.phase()
		if name == "choosePoison" or name == "chooseRoute" then
			if (value == 1 or value == 2) and Net.allow(player, name, 0.3) then
				if name == "choosePoison" then
					Survival.answerPoison(rec, value)
				elseif Actions.onRoute then
					Actions.onRoute(rec, value)
				end
			end
			return
		elseif name == "lamp" then
			if type(value) == "string" and Net.allow(player, name, 0.3) then
				Profile.chooseLight(rec, value)
			end
			return
		end

		local act = ACT[name]
		if not act or (phase ~= "SURVIVE" and phase ~= "BOSS") then
			return
		end
		local number = type(value) == "number" and value >= 1 and value <= 20 and value % 1 == 0 and value or nil
		if NEEDS_NUMBER[name] and not number then
			return
		end
		if not Net.allow(player, name, RATES[name] or 0.15) then
			return
		end
		-- The turned can only strike. Everyone else must be able to act.
		if Session.canAct(rec) and not rec.resting or rec.turned and name == "strike" then
			act(rec, number, value == true)
		end
	end)
end

return Actions
