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
-- Holiday skins: sold only while their event is on (see Holidays.lua).
Cosmetics.Skins.Sweetheart = { product = "SweetheartSkin", holiday = "Valentines", text = "Pink lawn with glowing hearts", lawn = rgb(255, 150, 185), material = Enum.Material.SmoothPlastic, post = rgb(255, 255, 255), glow = rgb(255, 40, 90), spark = rgb(255, 120, 160) }
Cosmetics.Skins.Pastel = { product = "PastelSkin", holiday = "EggHunt", text = "Pastel lawn with spring lights", lawn = rgb(190, 235, 190), material = Enum.Material.SmoothPlastic, post = rgb(255, 240, 160), glow = rgb(170, 220, 255), spark = rgb(255, 190, 220) }
Cosmetics.Skins.Haunted = { product = "HauntedSkin", holiday = "Halloween", text = "Spooky purple lawn with pumpkin lights", lawn = rgb(60, 40, 85), material = Enum.Material.Slate, post = rgb(30, 25, 35), glow = rgb(255, 130, 20), spark = rgb(150, 255, 120) }
-- Featured skins: one is on sale each week, changing every Friday (UTC).
-- A skin comes back when its turn comes round again.
Cosmetics.Skins.Rainbow = { product = "RainbowSkin", featured = true, text = "Rainbow lawn and colourful lights", lawn = rgb(255, 120, 200), material = Enum.Material.Neon, post = rgb(255, 255, 255), glow = rgb(90, 200, 255), spark = rgb(255, 230, 90) }
Cosmetics.Skins.Ocean = { product = "OceanSkin", featured = true, text = "Deep blue lawn with bubble lights", lawn = rgb(40, 120, 200), material = Enum.Material.Glass, post = rgb(230, 240, 255), glow = rgb(120, 230, 255), spark = rgb(200, 245, 255) }
Cosmetics.Skins.Autumn = { product = "AutumnSkin", featured = true, text = "Orange leaf lawn with lantern lights", lawn = rgb(205, 120, 45), material = Enum.Material.Grass, post = rgb(110, 70, 40), glow = rgb(255, 170, 60), spark = rgb(255, 200, 90) }
Cosmetics.Skins.Neon = { product = "NeonSkin", featured = true, text = "Glowing green lawn with neon lights", lawn = rgb(60, 255, 140), material = Enum.Material.Neon, post = rgb(20, 20, 30), glow = rgb(255, 60, 220), spark = rgb(120, 255, 255) }
Cosmetics.Featured = { "Rainbow", "Ocean", "Autumn", "Neon" }
-- Season pass skin for months other than December.
Cosmetics.Skins.Royal = { earn = "Season Pass", text = "Royal purple lawn with golden lights", lawn = rgb(110, 60, 170), material = Enum.Material.Fabric, post = rgb(255, 205, 50), glow = rgb(255, 205, 50), spark = rgb(255, 235, 150) }
Cosmetics.SkinOrder = { "Candy", "Lava", "Space", "Gingerbread", "Royal", "Sweetheart", "Pastel", "Haunted", "Rainbow", "Ocean", "Autumn", "Neon" }

local WEEK = 7 * 24 * 3600
local FIRST_FRIDAY = 24 * 3600 -- 2 January 1970 was a Friday

-- The featured skin for the week containing `now`, and when it leaves.
function Cosmetics.featured(now)
	local week = math.floor((now - FIRST_FRIDAY) / WEEK)
	local name = Cosmetics.Featured[week % #Cosmetics.Featured + 1]
	return name, FIRST_FRIDAY + (week + 1) * WEEK
end

-- Things pets wear. All of a player's equipped pets wear whatever is
-- switched on (one `hat` at a time). `earn` items are free rewards; the rest come in pet packs.
Cosmetics.Wear = {
	Crown = { text = "Royal Pup Pack", hat = true },
	Cape = { text = "Royal Pup Pack" },
	["Party Hat"] = { text = "Party Bunny Pack", hat = true },
	Sunglasses = { text = "Party Bunny Pack" },
	["Flower Crown"] = { earn = "Reach Level 5", hat = true },
	["Viking Helmet"] = { earn = "Help beat a boss", hat = true },
	-- Earned out in the Wilds (see WildsQuests.lua).
	["Straw Hat"] = { earn = "Return 3 lost things", hat = true },
	["Alien Antennae"] = { earn = "Fix the crashed UFO", hat = true },
	-- Winter Pass pieces.
	["Elf Hat"] = { earn = "Winter Pass tier 5", hat = true },
	["Winter Scarf"] = { earn = "Winter Pass tier 12" },
	["Santa Hat"] = { text = "Winter Pass Premium", hat = true },
	["Reindeer Antlers"] = { text = "Winter Pass Premium", hat = true },
	-- Monthly season pass pieces.
	["Top Hat"] = { earn = "Season Pass tier 5", hat = true },
	["Bow Tie"] = { earn = "Season Pass tier 12" },
	["Wizard Hat"] = { text = "Season Pass Premium", hat = true },
	Halo = { text = "Season Pass Premium", hat = true },
}
Cosmetics.WearOrder = { "Crown", "Cape", "Party Hat", "Sunglasses", "Flower Crown", "Viking Helmet", "Straw Hat", "Alien Antennae", "Elf Hat", "Winter Scarf", "Santa Hat", "Reindeer Antlers", "Top Hat", "Bow Tie", "Wizard Hat", "Halo" }

-- Funny looks for the Meteor Shower (Silly Meteor Pack). Looks only.
Cosmetics.Meteors = {
	["Rubber Ducks"] = { icon = "🦆" },
	["Disco Balls"] = { icon = "🪩" },
	["Giant Pizzas"] = { icon = "🍕" },
}
Cosmetics.MeteorOrder = { "Rubber Ducks", "Disco Balls", "Giant Pizzas" }

return Cosmetics
