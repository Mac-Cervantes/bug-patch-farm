--!strict
-- Harvest mutations. Each one rolls independently on every harvest, and their
-- multipliers stack (Golden + Rainbow = x20 * x50). Harvest mutations are earned
-- by playing, so they are not paid random items under Roblox policy.

export type MutationInfo = {
	name: string,
	chance: number, -- 0..1 per harvest
	multiplier: number,
	color: Color3,
	swarmOnly: boolean?, -- only rolls during a Swarm Weekend (milestone 3)
}

local Mutations = {}

Mutations.List = {
	{ name = "Big", chance = 0.10, multiplier = 2, color = Color3.fromRGB(150, 255, 150) },
	{ name = "Shocked", chance = 0.02, multiplier = 5, color = Color3.fromRGB(120, 200, 255) },
	{ name = "Golden", chance = 0.01, multiplier = 20, color = Color3.fromRGB(255, 215, 0) },
	{ name = "Crystal", chance = 0.005, multiplier = 15, color = Color3.fromRGB(180, 240, 255), swarmOnly = true },
	{ name = "Rainbow", chance = 0.001, multiplier = 50, color = Color3.fromRGB(255, 100, 255) },
} :: { MutationInfo }

Mutations.ByName = {} :: { [string]: MutationInfo }
for _, m in Mutations.List do
	Mutations.ByName[m.name] = m
end

-- Rolls mutations for one harvest. `bonus` maps mutation name -> extra chance
-- multiplier (for example Golden Sprinkler = { Golden = 2 }); "All" boosts every mutation.
function Mutations.roll(rng: Random, isSwarmWeekend: boolean, bonus: { [string]: number }?): ({ string }, number)
	local got = {}
	local total = 1
	for _, m in Mutations.List do
		if m.swarmOnly and not isSwarmWeekend then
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

return Mutations
