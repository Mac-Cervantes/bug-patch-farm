-- Seed Shop: rotates stock every RestockSeconds. Every player on the server sees
-- the same seeds, but each player has their own remaining stock count.
-- Coins are earned only by playing, so the restock roll is free and needs no
-- odds disclosure. Never sell a Robux restock: that would be a paid random item.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Seeds = require(ReplicatedStorage.Shared.Seeds)

local ShopService = {}

local rng = Random.new()
local currentStock = {} -- [seedName] = units per player this restock
local restockAt = 0
local remaining = {} -- [Player] = { [seedName] = units left }

local DataService
local onChanged -- function(player) called when a player's state should resync
local notify -- function(player, text, color?)

local function rollStock()
	local stock = {}
	for _, name in Seeds.Order do
		local info = Seeds.ByName[name]
		if rng:NextNumber() < info.restockChance then
			stock[name] = rng:NextInteger(info.stock[1], info.stock[2])
		end
	end
	return stock
end

local function resetPlayer(player)
	local copy = {}
	for name, count in currentStock do
		copy[name] = count
	end
	remaining[player] = copy
end

local function restock()
	currentStock = rollStock()
	restockAt = os.time() + GameConfig.RestockSeconds
	local rarest = nil
	for name in currentStock do
		local info = Seeds.ByName[name]
		if info.restockChance <= 0.15 and (not rarest or info.restockChance < Seeds.ByName[rarest].restockChance) then
			rarest = name
		end
	end
	for _, player in Players:GetPlayers() do
		resetPlayer(player)
		onChanged(player)
		if rarest then
			local info = Seeds.ByName[rarest]
			notify(player, ("%s %s seed is in the Seed Shop!"):format(info.rarity, rarest), Seeds.RarityColors[info.rarity])
		else
			notify(player, "The Seed Shop restocked.")
		end
	end
end

function ShopService.getView(player)
	local items = {}
	for _, name in Seeds.Order do
		if currentStock[name] then
			table.insert(items, { name = name, left = (remaining[player] and remaining[player][name]) or 0 })
		end
	end
	return { items = items, restockAt = restockAt }
end

function ShopService.buy(player, seedName)
	if typeof(seedName) ~= "string" then
		return false, "Invalid seed."
	end
	local info = Seeds.get(seedName)
	local data = DataService.get(player)
	local left = remaining[player] and remaining[player][seedName]
	if not info or not data then
		return false, "Invalid seed."
	end
	if not left or left <= 0 then
		return false, "Sold out. Wait for the next restock!"
	end
	if data.coins < info.cost then
		return false, "Not enough Coins."
	end
	data.coins -= info.cost
	data.seeds[seedName] = (data.seeds[seedName] or 0) + 1
	remaining[player][seedName] = left - 1
	onChanged(player)
	return true
end

function ShopService.addPlayer(player)
	resetPlayer(player)
end

function ShopService.removePlayer(player)
	remaining[player] = nil
end

function ShopService.start(deps)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	currentStock = rollStock()
	restockAt = os.time() + GameConfig.RestockSeconds
	task.spawn(function()
		while true do
			task.wait(math.max(1, restockAt - os.time()))
			restock()
		end
	end)
end

return ShopService
