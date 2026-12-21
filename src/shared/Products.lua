-- Robux products. Create each one as a Developer Product in the Creator
-- Dashboard (Monetization > Developer Products), then paste its ID here.
-- While an id is 0 the game hides that purchase, so it is safe to play.
-- These IDs belong to experience 2098400974. A new experience needs new
-- products (they cannot be moved), so recreate them and replace the IDs.

local Products = {
	MeteorShower = { id = 3748675433, price = 49, name = "Meteor Shower" },
	StarterPack = { id = 3748675491, price = 99, name = "Starter Pack", pass = 2132333881 },
	DefenderPack = { id = 3748690836, price = 199, name = "Defender Pack", pass = 2128667800 },
	CandySkin = { id = 3748959257, price = 149, name = "Candy Garden" },
	LavaSkin = { id = 3748959263, price = 149, name = "Lava Garden" },
	SpaceSkin = { id = 3748959276, price = 149, name = "Space Garden" },
	SweetheartSkin = { id = 3748966933, price = 149, name = "Sweetheart Garden" }, -- Valentine's event only
	PastelSkin = { id = 3748966942, price = 149, name = "Pastel Garden" }, -- Egg Hunt event only
	HauntedSkin = { id = 3748966949, price = 149, name = "Haunted Garden" }, -- Halloween event only
	RoyalPupPack = { id = 3748959284, price = 149, name = "Royal Pup Pack", pass = 2129433568 },
	PartyBunnyPack = { id = 3748959294, price = 99, name = "Party Bunny Pack", pass = 2128787969 },
	WinterPass = { id = 3748961569, price = 299, name = "Winter Pass Premium" }, -- December season pass, premium track
	SillyMeteors = { id = 3748966417, price = 99, name = "Silly Meteor Pack", pass = 2129999931 }, -- looks only
	ConfettiBlaster = { id = 3748969089, price = 79, name = "Confetti Blaster" }, -- also sold for Coins (Bugs.Confetti.cost)
	ServerParty = { id = 3748973926, price = 99, name = "Server Party", seconds = 15 * 60 }, -- 2x Coins for everyone on the server
	SeasonPass = { id = 3748973940, price = 299, name = "Season Pass Premium" }, -- every month except December (Winter Pass)
	Fireworks = { id = 3748974012, price = 19, name = "Fireworks 5-Pack", count = 5 }, -- looks only
	RainbowSkin = { id = 3748974031, price = 149, name = "Rainbow Garden" }, -- featured skins: one on sale each week
	OceanSkin = { id = 3748974042, price = 149, name = "Ocean Garden" },
	AutumnSkin = { id = 3748974053, price = 149, name = "Autumn Garden" },
	NeonSkin = { id = 3748974075, price = 149, name = "Neon Garden" },
	Robot = { id = 3748675505, price = 25, name = "Personal Robot" }, -- 15 minutes of the Personal Robot

	-- Boosts: optional ways to speed the game up. Each has a fixed, stated effect.
	GrowBoost = { id = 3748675513, price = 39, name = "2x Grow Speed", boost = "grow", seconds = 30 * 60, text = "Everything you plant grows twice as fast for 30 minutes." },
	CoinBoost = { id = 3748675521, price = 49, name = "2x Coins", boost = "coins", seconds = 30 * 60, text = "Crops sell for double for 30 minutes." },
	-- Luck changes random chances, so the shop shows the exact odds before
	-- buying and it is hidden where Roblox restricts paid random items.
	LuckBoost = { id = 3748675527, price = 49, name = "2x Luck", boost = "luck", seconds = 30 * 60, text = "Mutation chances are doubled for 30 minutes." },
	InstantGrow = { id = 3748675538, price = 19, name = "Instant Grow", text = "Every plant in your garden finishes growing right now." },
}

-- Game passes: the one-time packs above with a `pass` id are also Roblox
-- game passes, so they show in the Store row on the game's page (made
-- 2026-12-21 on experience 2098400974). A pass is bought once and kept
-- forever. The game sells these packs through the pass, never through the
-- Developer Product, so nobody can pay twice; StoreService hands out the
-- contents when it sees the pass (on joining, or right after buying).
Products.PassKeys = { "StarterPack", "DefenderPack", "RoyalPupPack", "PartyBunnyPack", "SillyMeteors" }

-- Opens the right Roblox purchase window for a product.
function Products.prompt(marketplace, player, product)
	if product.pass and product.pass ~= 0 then
		marketplace:PromptGamePassPurchase(player, product.pass)
	else
		marketplace:PromptProductPurchase(player, product.id)
	end
end

-- Coin bundles: a fixed, stated amount of Coins, added right away.
Products.Coins = {
	{ id = 3748973953, price = 25, coins = 5000, name = "5,000 Coins" },
	{ id = 3748973983, price = 99, coins = 25000, name = "25,000 Coins" },
	{ id = 3748973997, price = 299, coins = 100000, name = "100,000 Coins" },
	{ id = 3748974007, price = 799, coins = 500000, name = "500,000 Coins" },
}

-- Robux eggs: the same eggs Rancher Roy sells for Coins, with the same odds.
-- These ARE paid random items, so the egg window shows every pet's chance and
-- the Shiny chance before buying, and the button is hidden where Roblox
-- restricts paid random items (PolicyService). The Queen's Egg is never sold.
Products.Eggs = {
	["Garden Egg"] = { id = 3748689549, price = 79 },
	["Farm Egg"] = { id = 3748689560, price = 99 },
	["Forest Egg"] = { id = 3748689567, price = 149 },
	["Bug Hunter Egg"] = { id = 3748689574, price = 179 },
	["Jungle Egg"] = { id = 3748689584, price = 249 },
	["Arctic Egg"] = { id = 3748689593, price = 399 },
	["Mythic Egg"] = { id = 3748688413, price = 599 },
}

-- Pick a Pet: choose the exact pet you want from a Coin egg at Rancher Roy.
-- One product per rarity. Nothing about it is random (the pet is the one
-- picked, never Shiny, with a fixed Ability), so it is not a paid random item.
-- Pets from the Queen's Egg and boss pets are never sold: they stay earned.
Products.Picks = {
	Common = { id = 3748688378, price = 149, name = "Pick a Common Pet" },
	Uncommon = { id = 3748688386, price = 199, name = "Pick an Uncommon Pet" },
	Rare = { id = 3748688389, price = 299, name = "Pick a Rare Pet" },
	Epic = { id = 3748688398, price = 499, name = "Pick an Epic Pet" },
	Legendary = { id = 3748688402, price = 999, name = "Pick a Legendary Pet" },
	Mythic = { id = 3748688406, price = 1499, name = "Pick a Mythic Pet" },
}
-- The Ability a picked pet comes with, by the pet's role.
Products.PickAbility = { grow = "Green Thumb", luck = "Lucky", guard = "Speedy" }

-- Packs listed in the Shop menu, in order. To add a pack: create its
-- Developer Product, add it above with its id and price, add its grant in
-- StoreService, then add a line here. `lines` is exactly what the buyer gets.
-- `once` packs can be bought one time per player (ownedFlag is the saved field).
Products.Packs = {
	{ key = "StarterPack", once = true, ownedFlag = "starterBought", lines = { "Bee pet (+6% grow speed)", "Laser Eyes Power", "10 Corn seeds", "5,000 Coins", "1 Meteor Shower", "Confetti Blaster" } },
	{ key = "DefenderPack", once = true, ownedFlag = "defenderBought", lines = { "Puppy guard pet", "Freeze Beam Power (slows attackers)", "3 Meteor Showers", "1 hour of the Personal Robot", "Stone Fence for your garden" } },
	{ key = "RoyalPupPack", once = true, lines = { "Puppy guard pet", "Crown for your pets", "Cape for your pets" } },
	{ key = "PartyBunnyPack", once = true, lines = { "Bunny pet", "Party Hat for your pets", "Sunglasses for your pets" } },
	{ key = "SillyMeteors", once = true, lines = { "Rubber Duck meteors", "Disco Ball meteors", "Giant Pizza meteors", "Looks only: same Meteor Shower" } },
	{ key = "MeteorShower", lines = { "1 Meteor Shower. Wipes out a whole attack, or blasts a boss." } },
}

-- Fixed contents of the Defender Pack: nothing random.
Products.DefenderPackContents = { pet = "Puppy", ability = "Speedy", power = "Freeze Beam", meteors = 3, robotPasses = 4, fenceTier = 2 }

-- Pet packs: a fixed pet (fixed Ability) plus outfit pieces. Nothing random.
Products.PetPackContents = {
	RoyalPupPack = { pet = "Puppy", ability = "Speedy", wear = { "Crown", "Cape" } },
	PartyBunnyPack = { pet = "Bunny", ability = "Green Thumb", wear = { "Party Hat", "Sunglasses" } },
}

-- Order shown in the Shop menu, under the packs.
Products.BoostOrder = { "GrowBoost", "CoinBoost", "LuckBoost", "InstantGrow" }

-- Fixed contents: nothing random, so no odds screen is needed.
Products.StarterPackContents = {
	coins = 5000,
	seeds = { Corn = 10 },
	pet = "Bee",
	power = "Laser Eyes",
	meteors = 1,
	lines = { "Bee pet (+6% grow speed)", "Laser Eyes Power", "10 Corn seeds", "5,000 Coins", "1 Meteor Shower", "Confetti Blaster" },
}

return Products
