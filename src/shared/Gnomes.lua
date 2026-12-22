-- Garden gnomes. Collectible statues that stand beside the garden and come
-- alive to fight when it is attacked. They are only earned by playing:
-- everyone starts with one, attackers sometimes drop one, and a Gnome Crate
-- costs Coins. Getting the same gnome again makes that gnome stronger.

local Gnomes = {}

-- Mac took gnomes out of the game on 2026-12-22. While this is false nobody
-- sees, buys or finds one; gnomes players already own stay in their save.
Gnomes.Enabled = false

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- `chance` is the weight for drops and crates. `damage` is per hit.
Gnomes.List = {
	{ name = "Garden Gnome", rarity = "Common", chance = 45, damage = 1, hat = rgb(220, 40, 40), coat = rgb(60, 110, 200) },
	{ name = "Fishing Gnome", rarity = "Common", chance = 25, damage = 1.5, hat = rgb(60, 170, 90), coat = rgb(230, 200, 70) },
	{ name = "Chef Gnome", rarity = "Uncommon", chance = 15, damage = 2, hat = rgb(250, 250, 250), coat = rgb(230, 230, 235) },
	{ name = "Ninja Gnome", rarity = "Rare", chance = 9, damage = 3, hat = rgb(30, 30, 40), coat = rgb(45, 45, 60) },
	{ name = "Wizard Gnome", rarity = "Epic", chance = 5, damage = 5, hat = rgb(120, 60, 200), coat = rgb(80, 50, 150), glow = true },
	{ name = "Golden Gnome", rarity = "Legendary", chance = 1, damage = 8, hat = rgb(255, 205, 50), coat = rgb(255, 190, 30), glow = true },
}
Gnomes.ByName = {}
for _, gnome in Gnomes.List do
	Gnomes.ByName[gnome.name] = gnome
end

Gnomes.Starter = "Garden Gnome"
Gnomes.DropChance = 0.02 -- per attacker defeated
Gnomes.CrateCost = 5000 -- Coins
Gnomes.MaxStars = 5 -- copies that count towards strength
Gnomes.StarBonus = 0.25 -- +25% damage per extra copy
Gnomes.HitEvery = 1 -- seconds between each gnome's hits

function Gnomes.roll(rng)
	local total = 0
	for _, gnome in Gnomes.List do
		total += gnome.chance
	end
	local pick = rng:NextNumber() * total
	for _, gnome in Gnomes.List do
		pick -= gnome.chance
		if pick <= 0 then
			return gnome
		end
	end
	return Gnomes.List[1]
end

function Gnomes.damage(gnome, copies)
	local stars = math.clamp(copies, 1, Gnomes.MaxStars)
	return gnome.damage * (1 + Gnomes.StarBonus * (stars - 1))
end

return Gnomes
