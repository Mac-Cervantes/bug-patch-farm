--!strict
-- Powers: collectible abilities that snap onto a pet (one per pet).
-- Players open Power Capsules to collect them, then give them to pets.
--   kind "combat": adds Guard damage plus a special effect in Swarm battles
--   kind "grow":   plants grow faster
--   kind "luck":   better mutation chances
-- Combat effects (slow, burn, chain...) are read by the Swarm system.

local Pets = require(script.Parent.Pets)

export type PowerInfo = {
	name: string,
	rarity: string,
	kind: string,
	color: Color3,
	effect: string, -- shown to players
	guard: number?,
	growSpeed: number?,
	luck: { [string]: number }?,
	hitsFlying: boolean?,
	slow: number?, -- 0.5 = bugs move 50% slower for 2 s
	burn: number?, -- damage per second for 3 s
	poison: number?, -- damage per second for 5 s
	chain: number?, -- extra bugs hit
	splash: number?, -- radius in studs
	freeze: number?, -- seconds frozen
	pull: number?, -- studs per second toward the pet
}

export type CapsuleInfo = {
	name: string,
	currency: string,
	cost: number,
	color: Color3,
	weekendOnly: boolean?,
	odds: { { power: string, chance: number } },
}

local Powers = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Powers.List = {
	{ name = "Bubble Blast", rarity = "Common", kind = "combat", color = rgb(150, 220, 255), guard = 2, splash = 4, effect = "Pops bubbles that push bugs back" },
	{ name = "Thorn Burst", rarity = "Common", kind = "combat", color = rgb(90, 160, 60), guard = 1, splash = 8, effect = "Thorns hit every bug nearby" },
	{ name = "Sunshine", rarity = "Common", kind = "grow", color = rgb(255, 230, 100), growSpeed = 0.05, effect = "+5% grow speed" },
	{ name = "Poison Spit", rarity = "Uncommon", kind = "combat", color = rgb(150, 230, 60), guard = 3, poison = 3, effect = "Poisons bugs for 5 seconds" },
	{ name = "Laser Eyes", rarity = "Uncommon", kind = "combat", color = rgb(255, 40, 40), guard = 5, hitsFlying = true, effect = "Long-range laser, hits flying bugs" },
	{ name = "Rain Dance", rarity = "Uncommon", kind = "grow", color = rgb(80, 140, 255), growSpeed = 0.10, effect = "+10% grow speed" },
	{ name = "Fire Breath", rarity = "Rare", kind = "combat", color = rgb(255, 120, 20), guard = 6, burn = 4, splash = 5, effect = "Sets bugs on fire" },
	{ name = "Freeze Beam", rarity = "Rare", kind = "combat", color = rgb(140, 230, 255), guard = 3, slow = 0.5, hitsFlying = true, effect = "Slows bugs by half" },
	{ name = "Lucky Clover", rarity = "Rare", kind = "luck", color = rgb(60, 200, 90), luck = { All = 1.2 }, effect = "All mutations x1.2" },
	{ name = "Lightning Zap", rarity = "Epic", kind = "combat", color = rgb(255, 255, 120), guard = 8, chain = 3, hitsFlying = true, effect = "Zaps chain to 3 more bugs" },
	{ name = "Golden Touch", rarity = "Epic", kind = "luck", color = rgb(255, 200, 0), luck = { Golden = 2 }, effect = "Golden chance x2" },
	{ name = "Ice Storm", rarity = "Legendary", kind = "combat", color = rgb(200, 240, 255), guard = 10, freeze = 2, splash = 12, effect = "Freezes every bug nearby" },
	{ name = "Solar Beam", rarity = "Legendary", kind = "combat", color = rgb(255, 250, 200), guard = 20, hitsFlying = true, effect = "Giant beam of sunlight" },
	{ name = "Time Warp", rarity = "Legendary", kind = "grow", color = rgb(190, 120, 255), growSpeed = 0.30, effect = "+30% grow speed" },
	{ name = "Black Hole", rarity = "Mythic", kind = "combat", color = rgb(60, 20, 90), guard = 25, pull = 6, splash = 15, effect = "Pulls bugs in and crushes them" },
} :: { PowerInfo }

Powers.ByName = {} :: { [string]: PowerInfo }
for _, p in Powers.List do
	Powers.ByName[p.name] = p
end

local function capsule(name, currency, cost, color, odds, weekendOnly)
	local list = {}
	for _, o in odds do
		table.insert(list, { power = o[1], chance = o[2] })
	end
	return { name = name, currency = currency, cost = cost, color = color, odds = list, weekendOnly = weekendOnly }
end

Powers.Capsules = {
	capsule("Power Capsule", "Coins", 10000, rgb(255, 120, 120), {
		{ "Bubble Blast", 20 }, { "Thorn Burst", 20 }, { "Sunshine", 18 }, { "Poison Spit", 12 }, { "Laser Eyes", 12 },
		{ "Rain Dance", 8 }, { "Fire Breath", 4 }, { "Freeze Beam", 4 }, { "Lucky Clover", 2 },
	}),
	capsule("Super Capsule", "Coins", 100000, rgb(120, 160, 255), {
		{ "Laser Eyes", 20 }, { "Rain Dance", 18 }, { "Poison Spit", 12 }, { "Fire Breath", 15 }, { "Freeze Beam", 15 },
		{ "Lucky Clover", 10 }, { "Lightning Zap", 5 }, { "Golden Touch", 3 }, { "Ice Storm", 1 }, { "Solar Beam", 0.7 }, { "Time Warp", 0.3 },
	}),
	capsule("Swarm Capsule", "BugShells", 150, rgb(170, 70, 220), {
		{ "Fire Breath", 30 }, { "Freeze Beam", 30 }, { "Lightning Zap", 20 }, { "Ice Storm", 10 }, { "Solar Beam", 6 }, { "Black Hole", 4 },
	}, true),
} :: { CapsuleInfo }

Powers.CapsuleByName = {} :: { [string]: CapsuleInfo }
for _, c in Powers.Capsules do
	Powers.CapsuleByName[c.name] = c
end

function Powers.rollCapsule(c: CapsuleInfo, rng: Random): string
	return Pets.roll(c.odds, rng, "power")
end

function Powers.describe(name: string): string
	local p = Powers.ByName[name]
	return p and p.effect or ""
end

Powers.HelperDamage = 1 -- damage per second from a pet that is not a guard pet

-- Adds up equipped pets and their Powers.
-- equipped: list of { name, shiny, power }
function Powers.totalBoosts(equipped: { any })
	local growSpeed, guard = 0, 0
	local luck: { [string]: number } = {}
	local fighters = {} -- for the Swarm system
	local function addLuck(tbl, scale)
		for key, mult in tbl or {} do
			luck[key] = (luck[key] or 1) * (1 + (mult - 1) * scale)
		end
	end
	for _, pet in equipped do
		local info = Pets.ByName[pet.name]
		if info then
			local scale = pet.shiny and 2 or 1
			growSpeed += (info.growSpeed or 0) * scale
			local petGuard = (info.guard or 0) * scale
			addLuck(info.luck, scale)
			local power = pet.power and Powers.ByName[pet.power]
			if power then
				growSpeed += power.growSpeed or 0
				petGuard += power.guard or 0
				addLuck(power.luck, 1)
			end
			guard += petGuard
			-- Every pet fights. Guard pets hit hard; the others help a little,
			-- so no pet just stands and watches.
			local damage = math.max(petGuard, Powers.HelperDamage * scale)
			if damage > 0 then
				table.insert(fighters, {
					pet = pet.name,
					damage = damage,
					hitsFlying = info.flying or (power and power.hitsFlying) or false,
					power = power and power.name or nil,
				})
			end
		end
	end
	return { growSpeed = growSpeed, guard = guard, luck = luck, fighters = fighters }
end

return Powers
