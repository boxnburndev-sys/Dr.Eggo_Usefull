local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Modules.Net)

local requestTimeout = 20
local confirmTime = 3
local maxSlots = 12

local TradeService = {}

local profiles
local requests = {}
local trades = {}
local tradeUpdate = Net.get("TradeUpdate")

local function isWholeNumber(n)
	return n >= 0 and n == math.floor(n)
end

local function sync(trade, kind)
	local offers = {}
	for player, offer in trade.Offers do
		offers[tostring(player.UserId)] = {
			Items = offer.Items,
			Coins = offer.Coins,
			Ready = trade.Ready[player],
		}
	end
	for player in trade.Offers do
		tradeUpdate:FireClient(player, kind or "State", offers)
	end
end

local function close(trade, reason)
	if not trade.Open then
		return
	end
	trade.Open = false
	trade.Countdown = nil
	for player in trade.Offers do
		trades[player] = nil
		if player.Parent == Players then
			tradeUpdate:FireClient(player, "Closed", reason)
		end
	end
end

local function unready(trade)
	trade.Countdown = nil
	for player in trade.Offers do
		trade.Ready[player] = false
	end
end

local function canAfford(data, offer)
	if data.Coins < offer.Coins then
		return false
	end
	for itemId, count in offer.Items do
		if (data.Inventory[itemId] or 0) < count then
			return false
		end
	end
	return true
end

local function move(from, to, offer)
	from.Coins -= offer.Coins
	to.Coins += offer.Coins
	for itemId, count in offer.Items do
		local left = from.Inventory[itemId] - count
		from.Inventory[itemId] = if left > 0 then left else nil
		to.Inventory[itemId] = (to.Inventory[itemId] or 0) + count
	end
end

local function commit(trade)
	local a, b = trade.A, trade.B
	local profileA, profileB = profiles:Get(a), profiles:Get(b)
	if not profileA or not profileB then
		close(trade, "Data isn't loaded for one of you.")
		return
	end

	local offerA, offerB = trade.Offers[a], trade.Offers[b]
	if not canAfford(profileA.Data, offerA) or not canAfford(profileB.Data, offerB) then
		close(trade, "One of the offers is no longer valid.")
		return
	end

	move(profileA.Data, profileB.Data, offerA)
	move(profileB.Data, profileA.Data, offerB)
	close(trade, "Completed")

	print(("[Trade] %d <-> %d completed"):format(a.UserId, b.UserId))
	task.spawn(profiles.Save, profiles, a)
	task.spawn(profiles.Save, profiles, b)
end

local function onRequest(player, targetId)
	local target = Players:GetPlayerByUserId(targetId)
	if not target or target == player or trades[player] or trades[target] then
		return
	end
	requests[target] = { From = player, Time = os.clock() }
	tradeUpdate:FireClient(target, "Request", player.UserId)
end

local function onRespond(player, accepted)
	local request = requests[player]
	requests[player] = nil
	if not request or not accepted then
		return
	end

	local from = request.From
	if os.clock() - request.Time > requestTimeout or from.Parent ~= Players then
		return
	end
	if trades[from] or trades[player] then
		return
	end

	local trade = {
		A = from,
		B = player,
		Open = true,
		Offers = {
			[from] = { Items = {}, Coins = 0 },
			[player] = { Items = {}, Coins = 0 },
		},
		Ready = { [from] = false, [player] = false },
	}
	trades[from] = trade
	trades[player] = trade
	sync(trade, "Opened")
end

local function onSetItem(player, itemId, count)
	local trade = trades[player]
	local profile = profiles:Get(player)
	if not trade or not profile or not isWholeNumber(count) then
		return
	end
	if count > (profile.Data.Inventory[itemId] or 0) then
		return
	end

	local items = trade.Offers[player].Items
	if count == 0 then
		items[itemId] = nil
	else
		local slots = 0
		for _ in items do
			slots += 1
		end
		if not items[itemId] and slots >= maxSlots then
			return
		end
		items[itemId] = count
	end

	unready(trade)
	sync(trade)
end

local function onSetCoins(player, amount)
	local trade = trades[player]
	local profile = profiles:Get(player)
	if not trade or not profile or not isWholeNumber(amount) or amount > profile.Data.Coins then
		return
	end
	trade.Offers[player].Coins = amount
	unready(trade)
	sync(trade)
end

local function onReady(player, ready)
	local trade = trades[player]
	if not trade then
		return
	end

	trade.Ready[player] = ready
	if not ready then
		trade.Countdown = nil
		sync(trade)
		return
	end

	if trade.Ready[trade.A] and trade.Ready[trade.B] then
		local token = {}
		trade.Countdown = token
		task.delay(confirmTime, function()
			if trade.Open and trade.Countdown == token then
				commit(trade)
			end
		end)
		sync(trade, "Confirming")
	else
		sync(trade)
	end
end

local function onCancel(player)
	local trade = trades[player]
	if trade then
		close(trade, player.Name .. " cancelled the trade.")
	end
end

function TradeService.init(profileStore)
	profiles = profileStore

	Net.on("TradeRequest", { args = { "number" }, rate = 1 }, onRequest)
	Net.on("TradeRespond", { args = { "boolean" }, rate = 2 }, onRespond)
	Net.on("TradeSetItem", { args = { "string", "number" }, rate = 8 }, onSetItem)
	Net.on("TradeSetCoins", { args = { "number" }, rate = 8 }, onSetCoins)
	Net.on("TradeReady", { args = { "boolean" }, rate = 4 }, onReady)
	Net.on("TradeCancel", { rate = 2 }, onCancel)

	Players.PlayerRemoving:Connect(function(player)
		requests[player] = nil
		for target, request in requests do
			if request.From == player then
				requests[target] = nil
			end
		end
		local trade = trades[player]
		if trade then
			close(trade, player.Name .. " left the game.")
		end
	end)
end

return TradeService
