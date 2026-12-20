-- Garden furniture and decor, sold by Designer Dash upstairs in the mall.
-- Looks only: nothing here changes how the game plays. Each piece is bought
-- once with Coins and stands in its own spot behind the owner's garden; the
-- owner can put it away or bring it back at the store. Benches and the
-- hammock can be sat on by anyone.

local Decor = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- `slot` is the piece's own spot: column (1 to 5, left to right) and row
-- (1 nearest the garden).
Decor.List = {
	{ name = "Pink Flamingo", cost = 1500, color = rgb(255, 120, 170), slot = { 1, 1 } },
	{ name = "Bench", cost = 2000, color = rgb(150, 100, 55), slot = { 2, 1 }, seat = true },
	{ name = "Lamp Post", cost = 3000, color = rgb(255, 230, 150), slot = { 3, 1 } },
	{ name = "Birdbath", cost = 4000, color = rgb(190, 195, 205), slot = { 4, 1 } },
	{ name = "Picnic Table", cost = 6000, color = rgb(170, 120, 70), slot = { 5, 1 } },
	{ name = "String Lights", cost = 8000, color = rgb(255, 210, 60), slot = { 3, 0 } },
	{ name = "Hammock", cost = 10000, color = rgb(90, 190, 220), slot = { 1, 2 }, seat = true },
	{ name = "Statue", cost = 25000, color = rgb(215, 215, 220), slot = { 3, 2 } },
	{ name = "Fountain", cost = 50000, color = rgb(110, 190, 255), slot = { 5, 2 } },
}
-- Attackers never go around decor: they smash straight through it. A
-- smashed piece lies broken where it stood until its owner fixes it, which
-- is free at the piece itself (walk up, tap Fix) or costs a few Coins from
-- the store. Broken pieces are never lost.
Decor.SmashRange = 7 -- studs from an attacker
Decor.RemoteFixCost = 200 -- Coins, per piece, when fixed from the store

Decor.ByName = {}
for _, item in Decor.List do
	Decor.ByName[item.name] = item
end

return Decor
