--!strict
-- Game-wide tuning values.

local GameConfig = {
	StartingCoins = 50,
	StartingSeeds = { Carrot = 6 },

	TilesPerPlot = 12, -- 3 columns x 4 rows
	PlotCount = 6, -- max players per server
	BackpackSize = 50, -- crops carried before you must sell

	-- Everyone starts with one soil tile. SoilCosts[n] is the Coin price of
	-- tile number n, and it climbs steeply on purpose.
	StartingSoil = 1,
	SoilCosts = { 0, 100, 500, 2500, 10000, 40000, 150000, 500000, 1500000, 5000000, 15000000, 50000000 },

	RestockSeconds = 300, -- Seed Shop restock interval
	AutosaveSeconds = 60,

	-- Harvest size roll: value is multiplied by a random size in this range.
	SizeMin = 0.8,
	SizeMax = 1.6,

	DataStoreName = "PlayerData_v1",
}

-- Swarm Weekend runs all of Saturday and Sunday, UTC.
function GameConfig.isSwarmWeekend(unixTime: number): boolean
	local weekday = tonumber(os.date("!%w", unixTime)) -- 0 = Sunday, 6 = Saturday
	return weekday == 0 or weekday == 6
end

return GameConfig
