--!strict
-- Pets and eggs. Each pet helps in up to three ways:
--   growSpeed: fraction faster growth (0.1 = plants grow 10% faster)
--   luck:      { [mutationName or "All"] = chance multiplier }
--   guard:     damage per second dealt to swarm bugs on your plot
-- Equipped pets' boosts add up (growSpeed adds, luck multiplies).

export type PetInfo = {
	name: string,
	rarity: string,
	color: Color3,
	growSpeed: number?,
	luck: { [string]: number }?,
	guard: number?,
	flying: boolean?, -- can hit flying bugs (Hornets)
}

export type EggInfo = {
	name: string,
	currency: string, -- "Coins" or "BugShells"
	cost: number,
	color: Color3,
	weekendOnly: boolean?,
	odds: { { pet: string, chance: number } }, -- chances in percent, total 100
}

local Pets = {}

Pets.ShinyChance = 1 / 50 -- any hatch; Shiny pets have double power
Pets.BaseSlots = 3
Pets.MaxInventory = 60

Pets.List = {
	{ name = "Bunny", rarity = "Common", color = Color3.fromRGB(245, 245, 245), growSpeed = 0.05 },
	{ name = "Frog", rarity = "Common", color = Color3.fromRGB(90, 200, 90), guard = 1 },
	{ name = "Bee", rarity = "Uncommon", color = Color3.fromRGB(255, 210, 50), growSpeed = 0.10 },
	{ name = "Hedgehog", rarity = "Uncommon", color = Color3.fromRGB(150, 110, 80), guard = 2, growSpeed = 0.05 },
	{ name = "Puppy", rarity = "Rare", color = Color3.fromRGB(210, 160, 110), guard = 3 },
	{ name = "Owl", rarity = "Rare", color = Color3.fromRGB(140, 100, 70), luck = { All = 1.3 } },
	{ name = "Guard Dog", rarity = "Epic", color = Color3.fromRGB(60, 50, 45), guard = 8 },
	{ name = "Golden Bee", rarity = "Legendary", color = Color3.fromRGB(255, 200, 0), growSpeed = 0.15, luck = { Golden = 1.5 } },
	{ name = "Dragonfly", rarity = "Legendary", color = Color3.fromRGB(60, 200, 255), guard = 12, flying = true },
	{ name = "Ladybug Knight", rarity = "Uncommon", color = Color3.fromRGB(220, 40, 40), guard = 4 },
	{ name = "Mantis", rarity = "Rare", color = Color3.fromRGB(120, 220, 60), guard = 6, flying = true },
	{ name = "Beetle Tank", rarity = "Epic", color = Color3.fromRGB(40, 60, 140), guard = 15 },
	{ name = "Bug Queen Jr.", rarity = "Mythic", color = Color3.fromRGB(180, 60, 220), guard = 25, flying = true, luck = { Crystal = 2 } },
} :: { PetInfo }

Pets.Eggs = {
	{
		name = "Garden Egg",
		currency = "Coins",
		cost = 1000,
		color = Color3.fromRGB(150, 220, 120),
		odds = {
			{ pet = "Bunny", chance = 45 },
			{ pet = "Frog", chance = 30 },
			{ pet = "Bee", chance = 15 },
			{ pet = "Puppy", chance = 8 },
			{ pet = "Golden Bee", chance = 2 },
		},
	},
	{
		name = "Bug Hunter Egg",
		currency = "Coins",
		cost = 15000,
		color = Color3.fromRGB(230, 140, 60),
		odds = {
			{ pet = "Puppy", chance = 40 },
			{ pet = "Hedgehog", chance = 30 },
			{ pet = "Owl", chance = 18 },
			{ pet = "Guard Dog", chance = 10 },
			{ pet = "Dragonfly", chance = 2 },
		},
	},
	{
		name = "Queen's Egg",
		currency = "BugShells",
		cost = 200,
		weekendOnly = true,
		color = Color3.fromRGB(170, 70, 220),
		odds = {
			{ pet = "Ladybug Knight", chance = 50 },
			{ pet = "Mantis", chance = 35 },
			{ pet = "Beetle Tank", chance = 13 },
			{ pet = "Bug Queen Jr.", chance = 2 },
		},
	},
} :: { EggInfo }

Pets.ByName = {} :: { [string]: PetInfo }
for _, p in Pets.List do
	Pets.ByName[p.name] = p
end
Pets.EggByName = {} :: { [string]: EggInfo }
for _, e in Pets.Eggs do
	Pets.EggByName[e.name] = e
end

function Pets.rollEgg(egg: EggInfo, rng: Random): string
	local roll = rng:NextNumber() * 100
	local acc = 0
	for _, entry in egg.odds do
		acc += entry.chance
		if roll < acc then
			return entry.pet
		end
	end
	return egg.odds[#egg.odds].pet
end

-- Adds up the boosts of a list of equipped pets ({ name, shiny }).
function Pets.totalBoosts(equipped: { { name: string, shiny: boolean? } })
	local growSpeed, guard = 0, 0
	local luck: { [string]: number } = {}
	for _, pet in equipped do
		local info = Pets.ByName[pet.name]
		if info then
			local power = pet.shiny and 2 or 1
			growSpeed += (info.growSpeed or 0) * power
			guard += (info.guard or 0) * power
			for key, mult in info.luck or {} do
				local boosted = 1 + (mult - 1) * power
				luck[key] = (luck[key] or 1) * boosted
			end
		end
	end
	return { growSpeed = growSpeed, guard = guard, luck = luck }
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
		table.insert(parts, ("%s luck x%.1f"):format(label, 1 + (mult - 1) * power))
	end
	return table.concat(parts, ", ")
end

return Pets
