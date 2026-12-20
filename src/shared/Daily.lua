--!strict
-- Daily reasons to come back: a 7-day login calendar, 3 daily quests, and
-- weather events. Days roll over at 00:00 UTC (6 PM Central).
-- Kid-friendly streak: missing a day pauses the calendar instead of
-- resetting it, so nobody loses progress for having a life.

local Daily = {}

function Daily.dayNumber(unixTime: number): number
	return unixTime // 86400
end

-- Login calendar. Rewards: coins, seeds = {name=count}, capsule = name, egg = name.
Daily.LoginRewards = {
	{ label = "500 Coins", coins = 500 },
	{ label = "3 Corn seeds", seeds = { Corn = 3 } },
	{ label = "2,500 Coins", coins = 2500 },
	{ label = "2 Pumpkin seeds", seeds = { Pumpkin = 2 } },
	{ label = "Free Power Capsule", capsule = "Power Capsule" },
	{ label = "10,000 Coins", coins = 10000 },
	{ label = "Free Forest Egg", egg = "Forest Egg" },
}

-- Quest templates. kind is what the game reports; amounts scale with the
-- player's progress tier (0 to 3).
Daily.QuestTemplates = {
	{ kind = "plant", text = "Plant %d seeds", amounts = { 10, 20, 40, 60 }, reward = { 300, 1500, 6000, 20000 } },
	{ kind = "harvest", text = "Harvest %d crops", amounts = { 10, 20, 40, 60 }, reward = { 400, 2000, 8000, 25000 } },
	{ kind = "sell", text = "Earn %d Coins at the Market", amounts = { 500, 5000, 50000, 300000 }, reward = { 300, 2500, 15000, 60000 } },
	{ kind = "mutation", text = "Harvest %d mutated crops", amounts = { 2, 4, 6, 10 }, reward = { 500, 3000, 12000, 40000 } },
	{ kind = "hatch", text = "Hatch %d eggs", one = "Hatch an egg", amounts = { 1, 2, 4, 6 }, reward = { 500, 3000, 12000, 40000 } },
	{ kind = "capsule", text = "Open %d Power Capsules", one = "Open a Power Capsule", amounts = { 1, 1, 2, 3 }, reward = { 1000, 4000, 15000, 50000 } },
	{ kind = "bugs", text = "Squash %d bugs", amounts = { 10, 20, 30, 40 }, reward = { 500, 3000, 12000, 40000 } },
	{ kind = "rare", text = "Harvest %d Rare-or-better crops", one = "Harvest a Rare-or-better crop", amounts = { 1, 3, 6, 10 }, reward = { 800, 4000, 15000, 50000 } },
}
Daily.QuestsPerDay = 3
Daily.AllQuestsBonus = { label = "Free Power Capsule", capsule = "Power Capsule" }

-- Weather. One event every WeatherEvery seconds, lasting WeatherLength.
-- mutationBoost multiplies those mutation chances while it's active.
Daily.WeatherEvery = 15 * 60
Daily.WeatherLength = 4 * 60
Daily.Weathers = {
	{ name = "Blizzard", chance = 12, text = "Blizzard! Frozen crops are 8x more likely.", color = Color3.fromRGB(170, 225, 255), mutationBoost = { Frozen = 8 } },
	{ name = "Rain", chance = 33, text = "Rain! Big crops are 3x more likely.", color = Color3.fromRGB(110, 160, 255), mutationBoost = { Big = 3 } },
	{ name = "Thunderstorm", chance = 30, text = "Thunderstorm! Shocked crops are 5x more likely.", color = Color3.fromRGB(120, 200, 255), mutationBoost = { Shocked = 5 } },
	{ name = "Golden Hour", chance = 20, text = "Golden Hour! Golden crops are 3x more likely.", color = Color3.fromRGB(255, 200, 60), mutationBoost = { Golden = 3 } },
	{ name = "Rainbow", chance = 5, text = "RAINBOW! Rainbow crops are 10x more likely!", color = Color3.fromRGB(255, 120, 230), mutationBoost = { Rainbow = 10 } },
}

return Daily
