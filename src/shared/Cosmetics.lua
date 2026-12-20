-- Looks-only extras: garden skins and things pets wear. None of them change
-- how the game plays. Each one is either in a pack with fixed, listed
-- contents (see Products.Packs) or earned by playing.

local Cosmetics = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Garden skins. `product` is the key in Products.
Cosmetics.Skins = {
	Candy = { product = "CandySkin", text = "Pink lawn, lollipops and sprinkles", lawn = rgb(255, 170, 210), material = Enum.Material.SmoothPlastic, post = rgb(255, 255, 255), glow = rgb(255, 90, 170), spark = rgb(255, 230, 120) },
	Lava = { product = "LavaSkin", text = "Dark rock lawn, glowing torches and embers", lawn = rgb(55, 40, 40), material = Enum.Material.Basalt, post = rgb(40, 30, 30), glow = rgb(255, 110, 20), spark = rgb(255, 160, 40) },
	Space = { product = "SpaceSkin", text = "Starry lawn, neon beacons and stars", lawn = rgb(30, 25, 70), material = Enum.Material.Glass, post = rgb(200, 210, 255), glow = rgb(120, 200, 255), spark = rgb(255, 255, 255) },
	-- Season reward: no product, earned on the Winter Pass premium track.
	Gingerbread = { earn = "Winter Pass", text = "Gingerbread lawn, candy canes and icing", lawn = rgb(170, 105, 55), material = Enum.Material.Sand, post = rgb(255, 255, 255), glow = rgb(235, 40, 50), spark = rgb(255, 255, 255) },
}
Cosmetics.SkinOrder = { "Candy", "Lava", "Space", "Gingerbread" }

-- Things pets wear. All of a player's equipped pets wear whatever is
-- switched on (one `hat` at a time). `earn` items are free rewards; the rest come in pet packs.
Cosmetics.Wear = {
	Crown = { text = "Royal Pup Pack", hat = true },
	Cape = { text = "Royal Pup Pack" },
	["Party Hat"] = { text = "Party Bunny Pack", hat = true },
	Sunglasses = { text = "Party Bunny Pack" },
	["Flower Crown"] = { earn = "Reach Level 5", hat = true },
	["Viking Helmet"] = { earn = "Help beat a boss", hat = true },
	-- Winter Pass pieces.
	["Elf Hat"] = { earn = "Winter Pass tier 5", hat = true },
	["Winter Scarf"] = { earn = "Winter Pass tier 12" },
	["Santa Hat"] = { text = "Winter Pass Premium", hat = true },
	["Reindeer Antlers"] = { text = "Winter Pass Premium", hat = true },
}
Cosmetics.WearOrder = { "Crown", "Cape", "Party Hat", "Sunglasses", "Flower Crown", "Viking Helmet", "Elf Hat", "Winter Scarf", "Santa Hat", "Reindeer Antlers" }

return Cosmetics
