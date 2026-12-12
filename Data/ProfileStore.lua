local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local lockExpire = 30 * 60
local autosaveEvery = 120

local ProfileStore = {}
ProfileStore.__index = ProfileStore

local function deepCopy(t)
	local copy = {}
	for k, v in t do
		copy[k] = if type(v) == "table" then deepCopy(v) else v
	end
	return copy
end

local function reconcile(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = if type(v) == "table" then deepCopy(v) else v
		elseif type(data[k]) == "table" and type(v) == "table" then
			reconcile(data[k], v)
		end
	end
end

local function retry(callback)
	local err
	for attempt = 1, 4 do
		local ok, result = pcall(callback)
		if ok then
			return true, result
		end
		err = result
		task.wait(attempt * 2)
	end
	warn("[ProfileStore] gave up: " .. tostring(err))
	return false, err
end

function ProfileStore.new(name, template)
	local self = setmetatable({}, ProfileStore)
	self.store = DataStoreService:GetDataStore(name)
	self.template = template
	self.profiles = {}
	self.jobId = if RunService:IsStudio() then "studio" else game.JobId

	task.spawn(function()
		while true do
			task.wait(autosaveEvery)
			for player, profile in table.clone(self.profiles) do
				if self.profiles[player] == profile then
					task.spawn(self.write, self, profile.Key, profile.Data, false)
					task.wait(1)
				end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in self.profiles do
			pending += 1
			task.spawn(function()
				self:Release(player)
				pending -= 1
			end)
		end
		while pending > 0 do
			task.wait()
		end
	end)

	return self
end

function ProfileStore:write(key, data, release)
	local owned = true
	local ok = retry(function()
		return self.store:UpdateAsync(key, function(saved)
			if saved and saved.Lock and saved.Lock.JobId ~= self.jobId then
				owned = false
				return nil
			end
			owned = true
			return {
				Data = data,
				Lock = if release then nil else { JobId = self.jobId, Time = os.time() },
			}
		end)
	end)
	if ok and not owned then
		warn("[ProfileStore] " .. key .. " is locked by another server, skipped save")
	end
	return ok and owned
end

function ProfileStore:Load(player)
	local key = "Player_" .. player.UserId

	for _ = 1, 5 do
		if player.Parent ~= Players then
			return nil
		end

		local claimed = false
		local ok, saved = retry(function()
			return self.store:UpdateAsync(key, function(saved)
				saved = saved or { Data = deepCopy(self.template) }
				local lock = saved.Lock
				if lock and lock.JobId ~= self.jobId and os.time() - lock.Time < lockExpire then
					claimed = false
					return nil
				end
				claimed = true
				saved.Lock = { JobId = self.jobId, Time = os.time() }
				return saved
			end)
		end)

		if not ok then
			player:Kick("Couldn't load your data, please rejoin.")
			return nil
		end

		if claimed then
			if player.Parent ~= Players then
				self:write(key, saved.Data, true)
				return nil
			end
			reconcile(saved.Data, self.template)
			local profile = { Key = key, Data = saved.Data, Player = player }
			self.profiles[player] = profile
			return profile
		end

		task.wait(6)
	end

	player:Kick("Your data is still open on another server. Try again in a minute.")
	return nil
end

function ProfileStore:Get(player)
	return self.profiles[player]
end

function ProfileStore:Save(player)
	local profile = self.profiles[player]
	if not profile then
		return false
	end
	return self:write(profile.Key, profile.Data, false)
end

function ProfileStore:Release(player)
	local profile = self.profiles[player]
	if not profile then
		return
	end
	self.profiles[player] = nil
	self:write(profile.Key, profile.Data, true)
end

return ProfileStore
