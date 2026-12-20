-- Player level. XP comes only from playing (planting, harvesting, selling,
-- hatching, beating attackers). Each level up pays Coins, every 5th level a
-- free egg, and the level shows on the HUD and on the giant face badge.
-- There is no way to buy XP.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local LevelService = {}

local DataService, onChanged, notify, announce, PetService
LevelService.onLevelChanged = nil -- set by Main: function(player, level)

local L = GameConfig.Levels

local function need(level)
	return L.BaseXp + L.XpPerLevel * (level - 1)
end

local function ensure(data)
	data.level = data.level or 1
	data.xp = data.xp or 0
end

function LevelService.view(player)
	local data = DataService.get(player)
	if not data then
		return { level = 1, xp = 0, need = need(1) }
	end
	ensure(data)
	return { level = data.level, xp = math.floor(data.xp), need = need(data.level) }
end

function LevelService.level(player)
	local data = DataService.get(player)
	return data and data.level or 1
end

-- `kind` is the same word the daily quests track ("harvest", "sell"...).
function LevelService.track(player, kind, amount)
	local data = DataService.get(player)
	local per = L.Xp[kind]
	if not data or not per then
		return
	end
	ensure(data)
	local gained = per * (amount or 1)
	if kind == "sell" then
		gained = math.min(L.SellXpMax, per * math.sqrt(amount or 0)) -- big sales give more, but not endlessly
	end
	data.xp += gained
	local leveled = false
	while data.xp >= need(data.level) and data.level < L.Max do
		data.xp -= need(data.level)
		data.level += 1
		leveled = true
		local coins = L.CoinsPerLevel * data.level
		data.coins += coins
		local extra = ""
		if data.level % L.EggEvery == 0 then
			local eggName = L.Eggs[math.min(#L.Eggs, data.level // L.EggEvery)]
			local ok = PetService.hatch(player, eggName, true)
			if ok then
				extra = (" and a free %s"):format(eggName)
			end
		end
		notify(player, ("LEVEL %d! +%d Coins%s"):format(data.level, coins, extra), Color3.fromRGB(120, 220, 255), true)
		if data.level % 10 == 0 then
			announce(("%s reached Level %d!"):format(player.DisplayName, data.level), Color3.fromRGB(120, 220, 255))
		end
	end
	if leveled and LevelService.onLevelChanged then
		LevelService.onLevelChanged(player, data.level)
	end
	onChanged(player)
end

function LevelService.start(deps, petService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	PetService = petService
end

return LevelService
