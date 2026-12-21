--!strict
-- Game-wide tuning values.

local GameConfig = {
	StartingCoins = 50,
	StartingSeeds = { Carrot = 6 },

	PlotRadius = 100, -- studs from the middle of the map to each garden (was 75)
	-- The first half minute (see PlotService and BugService). A brand new player
	-- stands right at their soil, the first Carrot is ready in seconds and always
	-- comes out with this mutation (about 100 Coins, enough for a second tile).
	FirstCropSeconds = 5,
	FirstCropMutation = "Shocked",

	TilesPerPlot = 12, -- 3 columns x 4 rows
	PlotCount = 6, -- max players per server
	BackpackSize = 50, -- crops carried before you must sell

	-- Everyone starts with one soil tile. SoilCosts[n] is the Coin price of
	-- tile number n, and it climbs steeply on purpose.
	StartingSoil = 1,
	SoilCosts = { 0, 100, 500, 2500, 10000, 40000, 150000, 500000, 1500000, 5000000, 15000000, 50000000 },

	-- Prestige: once every soil tile is unlocked, a player can start over
	-- (Coins and soil reset, pets and seeds stay) for a permanent Coin bonus
	-- and an emblem on the giant face badge over their garden.
	PrestigeMax = 10,
	PrestigeCoinBonus = 0.5, -- +50% sale price per Prestige level
	PrestigeNames = { "Bronze", "Silver", "Gold", "Diamond", "Ruby", "Emerald", "Amethyst", "Star", "Legend", "Master" },
	PrestigeColors = {
		Color3.fromRGB(190, 120, 60), Color3.fromRGB(200, 205, 215), Color3.fromRGB(255, 200, 40), Color3.fromRGB(120, 220, 255), Color3.fromRGB(235, 50, 70),
		Color3.fromRGB(50, 205, 110), Color3.fromRGB(175, 90, 255), Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 120, 30), Color3.fromRGB(255, 60, 200),
	},

	-- Mystery Merchant: a hooded trader who visits the plaza at random.
	MerchantFirstDelay = 4 * 60, -- after the server starts
	MerchantGapMin = 10 * 60, -- seconds between visits
	MerchantGapMax = 18 * 60,
	MerchantSeconds = 120, -- how long each visit lasts
	MerchantLimit = 2, -- seeds per player per visit

	-- The Wilds: the forest ring outside the gardens (see WildsService).
	Wilds = {
		Inner = 130, -- just past the gardens, so attackers come out of the Wilds -- studs from the middle of the map where the Wilds begin
		Outer = 196, -- the hills start just beyond this
		Pond = Vector3.new(150, 0, 95), -- seeds never land in the pond (see Scenery.lua)
		Seeds = 18, -- glowing seeds lying around at any time
		SeedDeep = 26, -- studs past the edge where the deep woods (most seeds, all the better ones) begin
		-- Buried treasure: X marks to dig up. Treasure is carried like seeds.
		Treasures = 4, -- X marks on the map at any time
		TreasureRespawn = 45, -- seconds until a dug-up X is replaced
		DigSeconds = 4, -- how long to stay on the X
		DigRange = 5,
		TreasureCoins = 60, -- times the danger level, times 1 to 2 (was 250: money was too easy)
		TreasureSeeds = { { "Uncommon", 60 }, { "Rare", 32 }, { "Epic", 7.5 }, { "Legendary", 0.5 } }, -- was 9% Legendary and 1% Mythic, worth about 18,000 Coins a dig
		SeedRespawn = 12, -- seconds until a picked-up seed is replaced
		LevelEvery = 20, -- seconds out there per danger level
		FirstWolf = 25, -- seconds before the first pack: time to grab a few seeds near the edge
		WolfEvery = 18, -- seconds of peace after a pack is beaten
		PackSize = 3, -- wolves hunt together and surround the player
		PackRing = 9, -- studs from the player where the circling wolves wait
		LungeSeconds = 2.5, -- how long each wolf gets before the next one lunges in
		MaxWolves = 3, -- hunting one player at once
		WolfHp = 22, -- per danger level
		WolfSpeed = 13, -- players walk at 16
		WolfSpeedPerLevel = 1.2,
		WolfSpeedMax = 24,
		WolfBite = 14, -- damage per bite, out of 100 health
		WolfBitePerLevel = 5,
		WolfCoins = 15, -- per danger level, when your pets beat one
		-- Fixed places deep in the woods (see WildsQuests.lua). Trees and finds keep clear.
		Sites = { Ufo = Vector3.new(-162, 0, -59), Cabin = Vector3.new(29, 0, 165), Den = Vector3.new(142, 0, -120), Garden = Vector3.new(-130, 0, 109), Lookout = Vector3.new(-28, 0, -158), Camp1 = Vector3.new(150, 0, 40), Camp2 = Vector3.new(-158, 0, 28), Camp3 = Vector3.new(55, 0, -150) },
		SafeRadius = 14, -- studs around a campfire where wolves will not come
		SafeRing = 19, -- how far back the pack waits while the player is somewhere safe
		BigfootEvery = { 90, 200 }, -- seconds between Bigfoot peeking out
		FireflyCount = 12, -- out at night
		FirefliesPerLantern = 5,
		BabyEvery = 300, -- seconds between lost baby animals
		BabyCoins = 50,
		CraterSeconds = 240, -- how long a meteor crater stays
		Alpha = { Hp = 300, Bite = 18, Speed = 14, Coins = 150, RestSeconds = 300 }, -- the den's mini-boss
		LostEvery = 240, -- seconds after one lost thing is returned before a vendor loses the next
		LostCoins = 75, -- Coins for bringing a vendor's lost thing home
		ShipParts = 3, -- parts the crashed UFO needs
		UfoCoins = 80, -- Coins for fixing it again (the first time gives a pet hat)
		HermitCoins = 120, -- Coins for the Hermit's daily quest
		HermitGnomeEvery = 3, -- every 3rd finished quest he also carves a gnome
		Cooldown = 5 * 60, -- no foraging for this long after the wolves win
		RescueSeconds = 15, -- a caught player's teammate has this long to reach them
		RescueRange = 9,
	},

	-- Player level (see LevelService). XP needed for the next level is
	-- BaseXp + XpPerLevel for each level already gained.
	Levels = {
		Max = 100,
		BaseXp = 40,
		XpPerLevel = 30,
		Xp = { plant = 1, harvest = 3, sell = 0.5, hatch = 15, capsule = 10, bugs = 2, mutation = 6, rare = 6 },
		SellXpMax = 60, -- most XP one trip to the Market can give
		CoinsPerLevel = 40, -- times the new level
		EggEvery = 5, -- a free egg every this many levels
		Eggs = { "Garden Egg", "Garden Egg", "Farm Egg", "Farm Egg", "Forest Egg", "Forest Egg", "Jungle Egg" },
	},

	-- Night time (see NightService).
	Night = { FirstDelay = 6 * 60, Seconds = 4 * 60, Every = 16 * 60 },

	RestockSeconds = 300, -- Seed Shop restock interval
	AutosaveSeconds = 60,

	-- Harvest size roll: value is multiplied by a random size in this range.
	SizeMin = 0.8,
	SizeMax = 1.6,

	DataStoreName = "PlayerData_v2", -- v2 on 2026-12-20: Mac asked for a full reset before launch. Old saves are still in PlayerData_v1.
}

-- Swarm Weekend runs all of Saturday and Sunday, UTC.
function GameConfig.isSwarmWeekend(unixTime: number): boolean
	local weekday = tonumber(os.date("!%w", unixTime)) -- 0 = Sunday, 6 = Saturday
	return weekday == 0 or weekday == 6
end

return GameConfig
