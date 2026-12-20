-- Loads, holds and saves each player's data with DataStores.
-- If a load fails, the player's data is marked unsafe and never saved, so a
-- DataStore outage can't wipe a real save with the default one.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local DataService = {}

local store = nil
local okStore, err = pcall(function()
	store = DataStoreService:GetDataStore(GameConfig.DataStoreName)
end)
if not okStore then
	warn("[DataService] DataStores unavailable, progress will not save:", err)
	if RunService:IsStudio() then
		warn("[DataService] Turn on Game Settings > Security > Enable Studio Access to API Services to test saving.")
	end
end

local profiles = {} -- [Player] = { data = table, canSave = boolean }

local function defaultData()
	local seeds = {}
	for name, count in GameConfig.StartingSeeds do
		seeds[name] = count
	end
	return {
		version = 1,
		coins = GameConfig.StartingCoins,
		seeds = seeds, -- [seedName] = count
		backpack = {}, -- list of { seed, size, mutations, value }
		tiles = {}, -- [tileIndex as string] = { seed, plantedAt }
		soil = GameConfig.StartingSoil, -- how many soil tiles are unlocked
		collection = {}, -- ["Carrot"] = true, ["Carrot:Golden"] = true
		stats = { harvested = 0, earned = 0 },
	}
end

-- Fills in fields added in later versions so old saves keep working.
local function reconcile(data)
	local template = defaultData()
	for key, value in template do
		if data[key] == nil then
			data[key] = value
		end
	end
	return data
end

local function key(player)
	return "u_" .. player.UserId
end

function DataService.load(player)
	if not store then
		profiles[player] = { data = defaultData(), canSave = false }
		return profiles[player].data
	end

	local loaded, ok = nil, false
	for attempt = 1, 3 do
		ok, loaded = pcall(function()
			return store:GetAsync(key(player))
		end)
		if ok then
			break
		end
		warn(("[DataService] Load attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(loaded)))
		task.wait(attempt)
	end

	if not ok then
		profiles[player] = { data = defaultData(), canSave = false }
		player:SetAttribute("DataWarning", "Your save couldn't load. Progress this session won't be saved.")
	else
		profiles[player] = { data = reconcile(loaded or defaultData()), canSave = true }
	end
	return profiles[player].data
end

function DataService.get(player)
	local profile = profiles[player]
	return profile and profile.data
end

function DataService.save(player)
	local profile = profiles[player]
	if not profile or not profile.canSave or not store then
		return
	end
	local ok, saveErr = pcall(function()
		store:UpdateAsync(key(player), function()
			return profile.data
		end)
	end)
	if not ok then
		warn("[DataService] Save failed for", player.Name, saveErr)
	end
end

function DataService.release(player)
	DataService.save(player)
	profiles[player] = nil
end

function DataService.start()
	task.spawn(function()
		while true do
			task.wait(GameConfig.AutosaveSeconds)
			for _, player in Players:GetPlayers() do
				task.spawn(DataService.save, player)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				DataService.save(player)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return DataService
