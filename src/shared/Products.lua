--!strict
-- Robux products. Create each one as a Developer Product in the Creator
-- Dashboard (Monetization > Developer Products), then paste its ID here.
-- While an id is 0 the game hides that purchase, so it is safe to play.

local Products = {
	MeteorShower = { id = 0, price = 49, name = "Meteor Shower" },
	StarterPack = { id = 0, price = 99, name = "Starter Pack" },
}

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
