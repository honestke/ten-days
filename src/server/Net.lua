-- The only doorway between clients and the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Net = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"
for _, name in ipairs({ "Fx", "Submit", "Skip", "Ready", "Act" }) do
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	Net[name] = remote
end
folder.Parent = ReplicatedStorage

local lastUse = {}

-- True if this player may do `key` now, at most once per `interval` seconds.
function Net.allow(player, key, interval)
	local mine = lastUse[player]
	if not mine then
		mine = {}
		lastUse[player] = mine
	end
	local now = os.clock()
	if mine[key] and now - mine[key] < interval then
		return false
	end
	mine[key] = now
	return true
end

Players.PlayerRemoving:Connect(function(player)
	lastUse[player] = nil
end)

function Net.fx(player, payload)
	Net.Fx:FireClient(player, payload)
end

function Net.fxAll(payload)
	Net.Fx:FireAllClients(payload)
end

function Net.notice(player, text, good)
	Net.fx(player, { kind = "Notice", text = text, good = good })
end

return Net
