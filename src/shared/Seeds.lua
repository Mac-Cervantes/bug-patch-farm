--!strict
-- Every seed in the game. Tune prices and timings here; nothing else hardcodes them.
-- restockChance: chance (0..1) the seed shows up in the shop on each restock.
-- stock: {min, max} units a player can buy per restock when it shows up.

export type SeedInfo = {
	name: string,
	rarity: string,
	cost: number, -- Coins
	growTime: number, -- seconds
	sellValue: number, -- Coins before size and mutation multipliers
	restockChance: number,
	stock: { number },
	color: Color3,
	wildOnly: boolean?, -- never sold or foraged: only found in a meteor crater in the Wilds
}

local Seeds = {}

Seeds.Rarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

Seeds.RarityColors = {
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(90, 200, 90),
	Rare = Color3.fromRGB(70, 140, 255),
	Epic = Color3.fromRGB(170, 80, 255),
	Legendary = Color3.fromRGB(255, 190, 40),
	Mythic = Color3.fromRGB(255, 60, 120),
}

local list: { SeedInfo } = {
	{ name = "Carrot", rarity = "Common", cost = 10, growTime = 30, sellValue = 18, restockChance = 1, stock = { 25, 40 }, color = Color3.fromRGB(255, 140, 0) },
	{ name = "Lettuce", rarity = "Common", cost = 12, growTime = 40, sellValue = 23, restockChance = 1, stock = { 25, 40 }, color = Color3.fromRGB(120, 220, 90) },
	{ name = "Corn", rarity = "Uncommon", cost = 50, growTime = 120, sellValue = 90, restockChance = 0.8, stock = { 10, 20 }, color = Color3.fromRGB(250, 220, 70) },
	{ name = "Tomato", rarity = "Uncommon", cost = 60, growTime = 150, sellValue = 110, restockChance = 0.8, stock = { 10, 20 }, color = Color3.fromRGB(230, 50, 40) },
	{ name = "Pumpkin", rarity = "Rare", cost = 400, growTime = 480, sellValue = 900, restockChance = 0.4, stock = { 4, 8 }, color = Color3.fromRGB(255, 120, 20) },
	{ name = "Watermelon", rarity = "Rare", cost = 450, growTime = 540, sellValue = 1000, restockChance = 0.4, stock = { 4, 8 }, color = Color3.fromRGB(40, 160, 60) },
	{ name = "Glow Mushroom", rarity = "Epic", cost = 3000, growTime = 1500, sellValue = 8000, restockChance = 0.15, stock = { 2, 4 }, color = Color3.fromRGB(80, 255, 230) },
	{ name = "Dragon Pepper", rarity = "Epic", cost = 3500, growTime = 1650, sellValue = 9000, restockChance = 0.15, stock = { 2, 4 }, color = Color3.fromRGB(200, 20, 20) },
	{ name = "Moonflower", rarity = "Legendary", cost = 25000, growTime = 3600, sellValue = 80000, restockChance = 0.05, stock = { 1, 1 }, color = Color3.fromRGB(200, 210, 255) },
	{ name = "Candy Tree", rarity = "Legendary", cost = 28000, growTime = 3900, sellValue = 90000, restockChance = 0.05, stock = { 1, 1 }, color = Color3.fromRGB(255, 150, 220) },
	{ name = "Starbloom", rarity = "Epic", cost = 0, growTime = 900, sellValue = 2500, restockChance = 0, stock = { 0, 0 }, color = Color3.fromRGB(255, 240, 120), wildOnly = true },
	{ name = "Starfruit Vine", rarity = "Mythic", cost = 200000, growTime = 10800, sellValue = 750000, restockChance = 0.01, stock = { 1, 1 }, color = Color3.fromRGB(255, 250, 120) },
}

Seeds.Order = {} :: { string }
Seeds.ByName = {} :: { [string]: SeedInfo }
for _, info in list do
	table.insert(Seeds.Order, info.name)
	Seeds.ByName[info.name] = info
end

function Seeds.get(name: string): SeedInfo?
	return Seeds.ByName[name]
end

return Seeds
