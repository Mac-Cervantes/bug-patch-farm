--!strict
-- Abilities: every pet is born with one random Ability, a small bonus that
-- works while the pet is equipped. Coach Flex at the Pet Gym rerolls it for
-- Coins. Coins are earned only by playing, so this is not a paid random item.
-- If a Robux reroll is ever added it must show these odds first and respect
-- PolicyService.ArePaidRandomItemsRestricted.

export type Ability = {
	name: string,
	kind: string, -- "speed" | "grow" | "luck" | "sell"
	value: number, -- 0.05 = 5%
	chance: number, -- percent, all abilities total 100
	tier: number, -- 1 small, 2 big, 3 huge
	text: string,
}

local Abilities = {}

local function ability(name, kind, value, chance, tier, text): Ability
	return { name = name, kind = kind, value = value, chance = chance, tier = tier, text = text }
end

Abilities.List = {
	ability("Speedy", "speed", 0.05, 18, 1, "You walk 5% faster"),
	ability("Green Thumb", "grow", 0.05, 18, 1, "Plants grow 5% faster"),
	ability("Lucky", "luck", 0.10, 18, 1, "10% more mutation luck"),
	ability("Coin Sniffer", "sell", 0.05, 18, 1, "Crops sell for 5% more"),
	ability("Zoomy", "speed", 0.10, 6, 2, "You walk 10% faster"),
	ability("Super Grower", "grow", 0.10, 6, 2, "Plants grow 10% faster"),
	ability("Super Lucky", "luck", 0.25, 6, 2, "25% more mutation luck"),
	ability("Gold Nose", "sell", 0.10, 6, 2, "Crops sell for 10% more"),
	ability("Turbo", "speed", 0.20, 2, 3, "You walk 20% faster"),
	ability("Treasure Hunter", "sell", 0.20, 2, 3, "Crops sell for 20% more"),
} :: { Ability }

Abilities.ByName = {} :: { [string]: Ability }
for _, a in Abilities.List do
	Abilities.ByName[a.name] = a
end

Abilities.TierColors = {
	Color3.fromRGB(200, 230, 200),
	Color3.fromRGB(110, 190, 255),
	Color3.fromRGB(255, 200, 60),
}

-- Coins to retrain a pet, by the pet's rarity.
Abilities.TrainCost = { Common = 250, Uncommon = 500, Rare = 1000, Epic = 2500, Legendary = 5000, Mythic = 10000 }

-- Rolls an ability. `except` (a name) is never returned, so training always
-- changes the pet.
function Abilities.roll(rng: Random, except: string?): string
	local total = 0
	for _, a in Abilities.List do
		if a.name ~= except then
			total += a.chance
		end
	end
	local roll = rng:NextNumber() * total
	local acc = 0
	local last = Abilities.List[1].name
	for _, a in Abilities.List do
		if a.name ~= except then
			acc += a.chance
			last = a.name
			if roll < acc then
				return a.name
			end
		end
	end
	return last
end

-- Adds up the abilities of the given (equipped) pets.
function Abilities.total(pets: { any })
	local sum = { speed = 0, grow = 0, luck = 0, sell = 0 }
	for _, pet in pets do
		local a = pet.ability and Abilities.ByName[pet.ability]
		if a then
			sum[a.kind] += a.value
		end
	end
	return sum
end

return Abilities
