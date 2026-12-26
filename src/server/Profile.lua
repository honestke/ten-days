-- Saved progress: endings, achievements, documents, cosmetics and statistics.
-- One server owns a profile at a time, so two servers can never overwrite
-- each other. If saving is unavailable, play goes on and nothing is written.
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(script.Parent.Net)

local Profile = {}

local LOCK_TIME = 180
local profiles = {}
local store

local function blank()
	return { endings = {}, achievements = {}, documents = {}, light = "Standard", stats = { runs = 0, kills = 0, days = 0 } }
end

local function attempt(fn)
	for try = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		task.wait(try)
	end
	return false
end

local function key(userId)
	return "player_" .. string.format("%d", userId)
end

-- Adds anything a save from an older version is missing.
local function fill(data)
	for name, value in pairs(blank()) do
		if type(data[name]) ~= type(value) then
			data[name] = value
		end
	end
	return data
end

function Profile.load(rec)
	if profiles[rec.userId] then
		return
	end
	local profile = { data = blank(), saved = false, passes = {} }
	profiles[rec.userId] = profile
	if store then
		local owned = false
		local ok = attempt(function()
			store:UpdateAsync(key(rec.userId), function(old)
				old = old or {}
				local lock = old.lock
				if lock and lock.server ~= game.JobId and os.time() - lock.time < LOCK_TIME then
					owned = false
					return nil
				end
				owned = true
				profile.data = fill(old.data or blank())
				return { data = profile.data, lock = { server = game.JobId, time = os.time() } }
			end)
		end)
		profile.saved = ok and owned
		if ok and not owned and rec.player then
			Net.notice(rec.player, "Your save is open in another server. Progress here will not be kept.", false)
		end
	end
	for name, id in pairs(Config.Passes) do
		if id > 0 and rec.player then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(rec.userId, id)
			end)
			profile.passes[name] = ok and has
		end
	end
	Profile.send(rec)
end

function Profile.save(userId, release)
	local profile = profiles[userId]
	if not profile or not profile.saved then
		return
	end
	attempt(function()
		store:UpdateAsync(key(userId), function(old)
			-- Another server took over: leave its data alone.
			if old and old.lock and old.lock.server ~= game.JobId then
				profile.saved = false
				return nil
			end
			return { data = profile.data, lock = not release and { server = game.JobId, time = os.time() } or nil }
		end)
	end)
end

function Profile.get(rec)
	local profile = profiles[rec.userId]
	return profile and profile.data or blank()
end

local function count(set)
	local n = 0
	for _ in pairs(set) do
		n = n + 1
	end
	return n
end

local function unlocked(rec, light)
	local profile = profiles[rec.userId]
	if light.needs then
		return profile.data.achievements[light.needs] == true
	elseif light.pass then
		return profile.passes[light.pass] == true
	end
	return true
end

function Profile.send(rec)
	local profile = profiles[rec.userId]
	if not rec.player or not profile then
		return
	end
	local lights = {}
	for _, light in ipairs(Items.Lights) do
		if unlocked(rec, light) then
			lights[light.id] = true
		end
	end
	rec.player:SetAttribute("Light", profile.data.light)
	Net.fx(rec.player, {
		kind = "Profile",
		achievements = profile.data.achievements,
		documents = profile.data.documents,
		endings = count(profile.data.endings),
		stats = profile.data.stats,
		lights = lights,
	})
end

function Profile.award(rec, name)
	local data = Profile.get(rec)
	if not data.achievements[name] and Items.Achievements[name] then
		data.achievements[name] = true
		if rec.player then
			Net.notice(rec.player, "Achievement: " .. Items.Achievements[name], true)
		end
		Profile.send(rec)
	end
end

function Profile.document(rec, index)
	local data = Profile.get(rec)
	-- Text keys: a saved table with gaps in its numbers would lose entries.
	data.documents["d" .. string.format("%d", index)] = true
	if count(data.documents) >= #Items.Documents then
		Profile.award(rec, "Archivist")
	end
	Profile.send(rec)
end

function Profile.ending(rec, name)
	local data = Profile.get(rec)
	data.endings[name] = true
	data.stats.runs = data.stats.runs + 1
	Profile.award(rec, name)
	Profile.send(rec)
end

function Profile.addStat(rec, name, amount)
	local stats = Profile.get(rec).stats
	stats[name] = (stats[name] or 0) + amount
end

function Profile.chooseLight(rec, id)
	for _, light in ipairs(Items.Lights) do
		if light.id == id and unlocked(rec, light) then
			Profile.get(rec).light = id
			Profile.send(rec)
		end
	end
end

function Profile.release(rec)
	Profile.save(rec.userId, true)
	profiles[rec.userId] = nil
end

function Profile.start()
	-- Fails in a place that has not been published, which is fine.
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("TenDays_v1")
	end)
	store = ok and result or nil
	task.spawn(function()
		while true do
			task.wait(60)
			for userId in pairs(profiles) do
				Profile.save(userId)
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for userId in pairs(profiles) do
			left = left + 1
			task.spawn(function()
				Profile.save(userId, true)
				left = left - 1
			end)
		end
		while left > 0 do
			task.wait(0.1)
		end
	end)
end

return Profile
