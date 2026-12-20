-- Robux products. Create each one as a Developer Product in the Creator
-- Dashboard (Monetization > Developer Products), then paste its ID here.
-- While an id is 0 the game hides that purchase, so it is safe to play.

local Products = {
	MeteorShower = { id = 0, price = 49, name = "Meteor Shower" },
	StarterPack = { id = 0, price = 99, name = "Starter Pack" },
	Robot = { id = 0, price = 25, name = "Personal Robot" }, -- 15 minutes of the Personal Robot

	-- Boosts: optional ways to speed the game up. Each has a fixed, stated effect.
	GrowBoost = { id = 0, price = 39, name = "2x Grow Speed", boost = "grow", seconds = 30 * 60, text = "Everything you plant grows twice as fast for 30 minutes." },
	CoinBoost = { id = 0, price = 49, name = "2x Coins", boost = "coins", seconds = 30 * 60, text = "Crops sell for double for 30 minutes." },
	-- Luck changes random chances, so the shop shows the exact odds before
	-- buying and it is hidden where Roblox restricts paid random items.
	LuckBoost = { id = 0, price = 49, name = "2x Luck", boost = "luck", seconds = 30 * 60, text = "Mutation chances are doubled for 30 minutes." },
	InstantGrow = { id = 0, price = 19, name = "Instant Grow", text = "Every plant in your garden finishes growing right now." },
}

-- Order shown in the Boosts shop.
Products.BoostOrder = { "GrowBoost", "CoinBoost", "LuckBoost", "InstantGrow" }

-- Fixed contents: nothing random, so no odds screen is needed.
Products.StarterPackContents = {
	coins = 5000,
	seeds = { Corn = 10 },
	pet = "Bee",
	power = "Laser Eyes",
	meteors = 1,
	lines = { "Bee pet (+6% grow speed)", "Laser Eyes Power", "10 Corn seeds", "5,000 Coins", "1 Meteor Shower" },
}

return Products
