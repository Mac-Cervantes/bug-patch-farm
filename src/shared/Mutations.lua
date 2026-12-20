--!strict
-- Crop mutations. Each one rolls independently when a crop finishes growing
-- (so you can see it glowing in the garden before you pick it), and their
-- multipliers stack (Golden + Rainbow = x20 * x50). Harvest mutations are earned
-- by playing, so they are not paid random items under Roblox policy.

export type MutationInfo = {
	name: string,
	chance: number, -- 0..1 per harvest
	multiplier: number,
	color: Color3,
	swarmOnly: boolean?, -- only rolls during a Swarm Weekend (milestone 3)
	nightOnly: boolean?, -- only rolls while it is night (see NightService)
}

local Mutations = {}

Mutations.List = {
	{ name = "Big", chance = 0.10, multiplier = 2, color = Color3.fromRGB(150, 255, 150) },
	{ name = "Shocked", chance = 0.02, multiplier = 5, color = Color3.fromRGB(120, 200, 255) },
	{ name = "Golden", chance = 0.01, multiplier = 20, color = Color3.fromRGB(255, 215, 0) },
	{ name = "Crystal", chance = 0.005, multiplier = 15, color = Color3.fromRGB(180, 240, 255), swarmOnly = true },
	{ name = "Frozen", chance = 0.004, multiplier = 10, color = Color3.fromRGB(150, 220, 255) },
	{ name = "Rainbow", chance = 0.001, multiplier = 50, color = Color3.fromRGB(255, 100, 255) },
	-- Night-only: the crop glows a soft moon blue.
	{ name = "Moonlit", chance = 0.08, multiplier = 8, color = Color3.fromRGB(150, 180, 255), nightOnly = true },
	-- A house-sized crop. Everyone on the server hears about it.
	{ name = "Giant", chance = 0.003, multiplier = 100, color = Color3.fromRGB(255, 150, 60) },
} :: { MutationInfo }

Mutations.ByName = {} :: { [string]: MutationInfo }
for _, m in Mutations.List do
	Mutations.ByName[m.name] = m
end

-- Rolls mutations for one harvest. `bonus` maps mutation name -> extra chance
-- multiplier (for example Golden Sprinkler = { Golden = 2 }); "All" boosts every mutation.
function Mutations.roll(rng: Random, isSwarmWeekend: boolean, bonus: { [string]: number }?, isNight: boolean?): ({ string }, number)
	local got = {}
	local total = 1
	for _, m in Mutations.List do
		if m.swarmOnly and not isSwarmWeekend then
			continue
		end
		if m.nightOnly and not isNight then
			continue
		end
		local chance = m.chance
		if bonus then
			chance *= (bonus[m.name] or 1) * (bonus.All or 1)
		end
		if rng:NextNumber() < chance then
			table.insert(got, m.name)
			total *= m.multiplier
		end
	end
	return got, total
end

-- Combined sell multiplier for a list of mutation names.
function Mutations.multiplier(names: { string }): number
	local total = 1
	for _, name in names do
		local m = Mutations.ByName[name]
		if m then
			total *= m.multiplier
		end
	end
	return total
end

return Mutations
