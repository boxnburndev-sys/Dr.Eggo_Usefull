local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ServerScriptService.Modules
local ProfileStore = require(Modules.ProfileStore)
local MovementCheck = require(Modules.MovementCheck)
local TradeService = require(Modules.TradeService)
local CrossServer = require(Modules.CrossServer)

local profiles = ProfileStore.new("PlayerData_v3", {
	Coins = 0,
	Inventory = {},
	Banned = false,
	Stats = {
		Playtime = 0,
		Joins = 0,
	},
})

local function onPlayerAdded(player)
	local profile = profiles:Load(player)
	if not profile then
		return
	end
	if profile.Data.Banned then
		player:Kick("You are banned from this game.")
		return
	end

	profile.Data.Stats.Joins += 1
	player:SetAttribute("Coins", profile.Data.Coins)
	player:SetAttribute("Loaded", true)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	profiles:Release(player)
end)

task.spawn(function()
	while true do
		task.wait(60)
		for _, player in Players:GetPlayers() do
			local profile = profiles:Get(player)
			if profile then
				profile.Data.Stats.Playtime += 60
				player:SetAttribute("Coins", profile.Data.Coins)
			end
		end
	end
end)

MovementCheck:Start()
TradeService.init(profiles)

CrossServer.subscribe("Bans", function(payload)
	local player = Players:GetPlayerByUserId(payload.UserId)
	local profile = player and profiles:Get(player)
	if profile then
		profile.Data.Banned = true
		player:Kick(payload.Reason or "You are banned from this game.")
	end
end)
