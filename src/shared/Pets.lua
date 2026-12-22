--!strict
-- Pets and eggs.
-- Each pet has a role and a rarity. The role decides how it helps:
--   grow:  plants grow faster       (growSpeed, 0.1 = 10% faster)
--   luck:  better mutation chances  (luck multiplier on all mutations)
--   guard: fights swarm bugs        (guard = damage per second)
-- Rarity sets how strong it is. A pet can override any number directly.
-- Each pet also has one Power slot (see Powers.lua).

export type PetInfo = {
	name: string,
	rarity: string,
	role: string,
	color: Color3,
	growSpeed: number?,
	luck: { [string]: number }?,
	guard: number?,
	flying: boolean?, -- can hit flying bugs (Hornets)
	earned: string?, -- where this pet is won (never in an egg)
	boss: string?, -- attack theme whose boss drops this pet (never in an egg)
}

export type EggInfo = {
	name: string,
	currency: string, -- "Coins" or "BugShells"
	cost: number,
	color: Color3,
	weekendOnly: boolean?,
	odds: { { pet: string, chance: number } }, -- percent, totals 100
}

local Pets = {}

Pets.ShinyChance = 1 / 50 -- Shiny pets have double power
Pets.BaseSlots = 1 -- one pet out at a time, for everyone
Pets.MaxInventory = 100

-- Strength per rarity, used to fill in each role's numbers.
local POWER = { Common = 1, Uncommon = 2, Rare = 3, Epic = 5, Legendary = 8, Mythic = 12 }

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- name, rarity, role, color, extra overrides
local raw = {
	-- Garden
	{ "Bunny", "Common", "grow", rgb(245, 245, 245) },
	{ "Frog", "Common", "guard", rgb(90, 200, 90) },
	{ "Chick", "Common", "luck", rgb(255, 230, 90) },
	{ "Mouse", "Uncommon", "luck", rgb(170, 170, 180) },
	{ "Bee", "Uncommon", "grow", rgb(255, 210, 50) },
	{ "Puppy", "Rare", "guard", rgb(210, 160, 110) },
	{ "Golden Bee", "Legendary", "grow", rgb(255, 200, 0), { luck = { Golden = 1.5 } } },
	-- Farm
	{ "Piglet", "Common", "grow", rgb(255, 170, 190) },
	{ "Lamb", "Common", "luck", rgb(250, 250, 240) },
	{ "Calf", "Uncommon", "grow", rgb(120, 90, 70) },
	{ "Goat", "Uncommon", "guard", rgb(200, 190, 170) },
	{ "Horse", "Rare", "guard", rgb(140, 90, 50) },
	{ "Llama", "Epic", "luck", rgb(235, 215, 180) },
	{ "Rainbow Pony", "Legendary", "luck", rgb(255, 130, 220) },
	-- Forest
	{ "Fox", "Common", "guard", rgb(240, 120, 40) },
	{ "Raccoon", "Common", "luck", rgb(110, 110, 120) },
	{ "Hedgehog", "Uncommon", "guard", rgb(150, 110, 80), { growSpeed = 0.05 } },
	{ "Owl", "Rare", "luck", rgb(140, 100, 70) },
	{ "Deer", "Rare", "grow", rgb(190, 140, 90) },
	{ "Wolf", "Epic", "guard", rgb(120, 125, 140) },
	{ "Silver Stag", "Legendary", "grow", rgb(210, 215, 230) },
	-- Jungle
	{ "Monkey", "Common", "luck", rgb(150, 100, 60) },
	{ "Parrot", "Uncommon", "luck", rgb(60, 200, 80), { flying = true } },
	{ "Toucan", "Uncommon", "grow", rgb(30, 30, 30) },
	{ "Sloth", "Rare", "grow", rgb(160, 140, 110) },
	{ "Tiger", "Epic", "guard", rgb(255, 140, 30) },
	{ "Gorilla", "Epic", "guard", rgb(60, 60, 65) },
	{ "Jade Panther", "Legendary", "guard", rgb(40, 180, 120) },
	-- Arctic
	{ "Penguin", "Uncommon", "luck", rgb(40, 40, 50) },
	{ "Seal", "Uncommon", "grow", rgb(170, 180, 190) },
	{ "Arctic Fox", "Rare", "guard", rgb(240, 245, 255) },
	{ "Snowy Owl", "Rare", "luck", rgb(250, 250, 255), { flying = true } },
	{ "Polar Bear", "Epic", "guard", rgb(245, 245, 240) },
	{ "Walrus", "Epic", "grow", rgb(150, 110, 90) },
	{ "Glacier Griffin", "Mythic", "guard", rgb(150, 220, 255), { flying = true } },
	-- Bug Hunter
	{ "Guard Dog", "Epic", "guard", rgb(60, 50, 45) },
	{ "Dragonfly", "Legendary", "guard", rgb(60, 200, 255), { flying = true } },
	-- Mythic
	{ "Unicorn", "Epic", "luck", rgb(255, 240, 255) },
	{ "Griffin", "Epic", "guard", rgb(200, 160, 80), { flying = true } },
	{ "Kitsune", "Legendary", "luck", rgb(255, 120, 60) },
	{ "Phoenix", "Legendary", "grow", rgb(255, 80, 30), { flying = true } },
	{ "Starlight Dragon", "Mythic", "guard", rgb(90, 80, 200), { flying = true, luck = { All = 1.3 } } },
	-- Swarm Weekend
	{ "Ladybug Knight", "Uncommon", "guard", rgb(220, 40, 40) },
	{ "Mantis", "Rare", "guard", rgb(120, 220, 60), { flying = true } },
	{ "Beetle Tank", "Epic", "guard", rgb(40, 60, 140) },
	{ "Bug Queen Jr.", "Mythic", "guard", rgb(180, 60, 220), { flying = true, luck = { Crystal = 2 } } },
	-- Earned only: beat the Alpha Wolf at the den in the Wilds. Never in an egg.
	{ "Wolf Pup", "Legendary", "guard", rgb(60, 62, 72), { earned = "Wolf Den" } },
	-- Boss pets: mini versions of each boss. Only won from boss fights.
	{ "Baby Queen Bug", "Mythic", "guard", rgb(60, 40, 30), { flying = true, boss = "Bugs" } },
	{ "Mini Zombie King", "Mythic", "guard", rgb(70, 110, 80), { flying = true, boss = "Zombies" } },
	{ "Shark Pup", "Mythic", "guard", rgb(80, 100, 125), { flying = true, boss = "Sharks" } },
	{ "Thunder Cub", "Mythic", "guard", rgb(200, 130, 50), { flying = true, boss = "Lions" } },
	{ "Tiny UFO", "Mythic", "guard", rgb(95, 100, 120), { flying = true, boss = "UFOs" } },
	{ "Mini Yeti", "Mythic", "guard", rgb(225, 235, 250), { flying = true, boss = "Snowmen" } },
	{ "Baby T-Rex", "Mythic", "guard", rgb(90, 150, 70), { flying = true, boss = "Dinos" } },
}

Pets.List = {} :: { PetInfo }
Pets.ByName = {} :: { [string]: PetInfo }
for _, r in raw do
	local power = POWER[r[2]]
	local info: any = { name = r[1], rarity = r[2], role = r[3], color = r[4] }
	if r[3] == "grow" then
		info.growSpeed = 0.03 * power
	elseif r[3] == "guard" then
		info.guard = power * 2
	elseif r[3] == "luck" then
		info.luck = { All = 1 + 0.06 * power }
	end
	for key, value in r[5] or {} do
		if key == "luck" and info.luck then
			for k, v in value do
				info.luck[k] = v
			end
		else
			info[key] = value
		end
	end
	table.insert(Pets.List, info)
	Pets.ByName[info.name] = info
end

local function egg(name, currency, cost, color, odds, weekendOnly)
	local list = {}
	for _, o in odds do
		table.insert(list, { pet = o[1], chance = o[2] })
	end
	return { name = name, currency = currency, cost = cost, color = color, odds = list, weekendOnly = weekendOnly }
end

Pets.Eggs = {
	egg("Garden Egg", "Coins", 1000, rgb(150, 220, 120), {
		{ "Bunny", 30 }, { "Frog", 25 }, { "Chick", 15 }, { "Mouse", 12 }, { "Bee", 10 }, { "Puppy", 6 }, { "Golden Bee", 2 },
	}),
	egg("Farm Egg", "Coins", 5000, rgb(240, 200, 140), {
		{ "Piglet", 28 }, { "Lamb", 25 }, { "Calf", 20 }, { "Goat", 14 }, { "Horse", 8 }, { "Llama", 4 }, { "Rainbow Pony", 1 },
	}),
	egg("Forest Egg", "Coins", 15000, rgb(70, 140, 70), {
		{ "Fox", 28 }, { "Raccoon", 24 }, { "Hedgehog", 18 }, { "Owl", 14 }, { "Deer", 9 }, { "Wolf", 6 }, { "Silver Stag", 1 },
	}),
	egg("Bug Hunter Egg", "Coins", 25000, rgb(230, 140, 60), {
		{ "Puppy", 40 }, { "Hedgehog", 30 }, { "Owl", 18 }, { "Guard Dog", 10 }, { "Dragonfly", 2 },
	}),
	egg("Jungle Egg", "Coins", 50000, rgb(40, 170, 90), {
		{ "Monkey", 28 }, { "Parrot", 24 }, { "Toucan", 18 }, { "Sloth", 14 }, { "Tiger", 9 }, { "Gorilla", 6 }, { "Jade Panther", 1 },
	}),
	egg("Arctic Egg", "Coins", 150000, rgb(180, 225, 255), {
		{ "Penguin", 28 }, { "Seal", 24 }, { "Arctic Fox", 18 }, { "Snowy Owl", 14 }, { "Polar Bear", 9 }, { "Walrus", 6.5 }, { "Glacier Griffin", 0.5 },
	}),
	egg("Mythic Egg", "Coins", 500000, rgb(200, 120, 255), {
		{ "Unicorn", 40 }, { "Griffin", 30 }, { "Kitsune", 18 }, { "Phoenix", 9 }, { "Starlight Dragon", 3 },
	}),
	egg("Queen's Egg", "BugShells", 200, rgb(170, 70, 220), {
		{ "Ladybug Knight", 50 }, { "Mantis", 35 }, { "Beetle Tank", 13 }, { "Bug Queen Jr.", 2 },
	}, true),
} :: { EggInfo }

-- Rancher Roy's stock rotates like the Seed Shop. Per restock:
-- { chance the egg shows up, fewest per player, most per player }.
Pets.Stock = {
	["Garden Egg"] = { 1, 3, 5 },
	["Farm Egg"] = { 0.9, 2, 4 },
	["Forest Egg"] = { 0.7, 2, 3 },
	["Bug Hunter Egg"] = { 0.5, 1, 3 },
	["Jungle Egg"] = { 0.45, 1, 2 },
	["Arctic Egg"] = { 0.3, 1, 2 },
	["Mythic Egg"] = { 0.12, 1, 1 },
	["Queen's Egg"] = { 1, 2, 3 }, -- Swarm Weekends only
} :: { [string]: { number } }

-- Shown on each egg in the shop menu, so players can see the rare ones exist
-- even when they are not in stock.
Pets.EggTier = {
	["Garden Egg"] = "Common",
	["Farm Egg"] = "Uncommon",
	["Forest Egg"] = "Rare",
	["Bug Hunter Egg"] = "Rare",
	["Jungle Egg"] = "Epic",
	["Arctic Egg"] = "Legendary",
	["Mythic Egg"] = "Mythic",
	["Queen's Egg"] = "Mythic",
} :: { [string]: string }

Pets.EggByName = {} :: { [string]: EggInfo }
for _, e in Pets.Eggs do
	Pets.EggByName[e.name] = e
end

function Pets.roll(odds: { any }, rng: Random, key: string): string
	local roll = rng:NextNumber() * 100
	local acc = 0
	for _, entry in odds do
		acc += entry.chance
		if roll < acc then
			return entry[key]
		end
	end
	return odds[#odds][key]
end

function Pets.rollEgg(egg: EggInfo, rng: Random): string
	return Pets.roll(egg.odds, rng, "pet")
end

-- One line describing what a pet does, for UI.
function Pets.describe(name: string, shiny: boolean?): string
	local info = Pets.ByName[name]
	if not info then
		return ""
	end
	local power = shiny and 2 or 1
	local parts = {}
	if info.growSpeed then
		table.insert(parts, ("+%d%% grow speed"):format(math.floor(info.growSpeed * power * 100 + 0.5)))
	end
	if info.guard then
		table.insert(parts, ("Guard %d"):format(info.guard * power))
	end
	for key, mult in info.luck or {} do
		local label = key == "All" and "all mutations" or key
		table.insert(parts, ("%s luck x%.2f"):format(label, 1 + (mult - 1) * power))
	end
	if info.flying then
		table.insert(parts, "hits flyers")
	end
	return table.concat(parts, ", ")
end

return Pets
