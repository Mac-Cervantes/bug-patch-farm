-- Garden furniture and decor, sold by Designer Dash upstairs in the mall.
-- Looks only: nothing here changes how the game plays. Pieces are bought
-- with Coins and stand in the owner's backyard, a fenced lawn beside the
-- garden with room for lots of them (the same piece can be bought many
-- times). The owner can put pieces into storage and bring them back for
-- free. Benches, picnic tables and hammocks can be sat on by anyone.

local Decor = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Decor.List = {
	{ name = "Pink Flamingo", cost = 1500, color = rgb(255, 120, 170) },
	{ name = "Bench", cost = 2000, color = rgb(150, 100, 55), seat = true },
	{ name = "Lamp Post", cost = 3000, color = rgb(255, 230, 150) },
	{ name = "Birdbath", cost = 4000, color = rgb(190, 195, 205) },
	{ name = "Picnic Table", cost = 6000, color = rgb(170, 120, 70) },
	{ name = "String Lights", cost = 8000, color = rgb(255, 210, 60) },
	{ name = "Hammock", cost = 10000, color = rgb(90, 190, 220), seat = true },
	{ name = "Statue", cost = 25000, color = rgb(215, 215, 220) },
	{ name = "Fountain", cost = 50000, color = rgb(110, 190, 255) },
	-- Earned, never sold: catch fireflies in the Wilds at night and carry them home.
	{ name = "Firefly Lantern", cost = 0, color = rgb(200, 255, 120), earn = "Catch 5 fireflies at night" },
}
-- Attackers never go around decor: they smash straight through it. A
-- smashed piece lies broken where it stood until its owner fixes it, which
-- is free at the piece itself (walk up, tap Fix) or costs a few Coins from
-- the store. Broken pieces are never lost.
Decor.SmashRange = 7 -- studs from an attacker
Decor.RemoteFixCost = 200 -- Coins, per piece, when fixed from the store

-- The backyard: a grid of spots, filled in order.
Decor.Yard = { Columns = 6, Rows = 4, Cell = 6.5, Gap = 10 } -- Gap: studs between the garden and the backyard

Decor.ByName = {}
for _, item in Decor.List do
	Decor.ByName[item.name] = item
end

return Decor
