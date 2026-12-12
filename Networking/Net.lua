local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local Net = {}
local buckets = {}

local function validArg(value, expected)
	local kind = typeof(value)
	if kind ~= expected then
		return false
	end
	if kind == "number" then
		return value == value and math.abs(value) < 1e6
	elseif kind == "string" then
		return #value <= 200 and utf8.len(value) ~= nil
	elseif kind == "Vector3" then
		return value == value and value.Magnitude < 1e6
	end
	return true
end

local function allowed(player, name, rate, args, ...)
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end

	local now = os.clock()
	local bucket = perPlayer[name]
	if not bucket then
		bucket = { tokens = rate, last = now }
		perPlayer[name] = bucket
	end
	bucket.tokens = math.min(rate, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1

	if select("#", ...) ~= #args then
		return false
	end
	for i, expected in args do
		if not validArg(select(i, ...), expected) then
			return false
		end
	end
	return true
end

function Net.get(name)
	return remotes:WaitForChild(name)
end

function Net.on(name, options, handler)
	local remote = remotes:WaitForChild(name)
	local args = options.args or {}
	local rate = options.rate or 10
	remote.OnServerEvent:Connect(function(player, ...)
		if allowed(player, name, rate, args, ...) then
			handler(player, ...)
		end
	end)
	return remote
end

function Net.handle(name, options, handler)
	local remote = remotes:WaitForChild(name)
	local args = options.args or {}
	local rate = options.rate or 5
	remote.OnServerInvoke = function(player, ...)
		if allowed(player, name, rate, args, ...) then
			return handler(player, ...)
		end
		return nil
	end
	return remote
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

return Net
