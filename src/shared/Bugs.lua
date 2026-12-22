--!strict
-- Swarm bugs and wave tuning.

local Bugs = {}

Bugs.Types = {
	-- bite: damage per second to a player it can reach. hunter: goes for players, not plants.
	Aphid = { hp = 1, speed = 9, size = 1.6, color = Color3.fromRGB(140, 220, 80), shells = 1, bite = 2 },
	Beetle = { hp = 3, speed = 6, size = 2.6, color = Color3.fromRGB(60, 40, 30), shells = 3, bite = 5 },
	Locust = { hp = 2, speed = 13, size = 2.0, color = Color3.fromRGB(200, 170, 60), shells = 4, bite = 3 },
	Hornet = { hp = 4, speed = 8, size = 2.0, color = Color3.fromRGB(255, 200, 0), shells = 6, flying = true, bite = 4, hunter = true },
}

-- Attack themes. Every attack picks one. Each theme dresses up the same four
-- attacker types (weak, tank, fast, flying), so balance stays the same and
-- only the look and the names change.
-- shape: "Ball" | "Block" | "Disc".  extra: "fin" | "ears" | "arms" | "dome" | "hat"
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
Bugs.Themes = {
	{
		name = "Bugs", one = "bug", title = "BUG SWARM",
		looks = {
			Aphid = { name = "Aphid", color = rgb(140, 220, 80), shape = "Ball" },
			Beetle = { name = "Beetle", color = rgb(60, 40, 30), shape = "Ball" },
			Locust = { name = "Locust", color = rgb(200, 170, 60), shape = "Ball" },
			Hornet = { name = "Hornet", color = rgb(255, 200, 0), shape = "Ball" },
		},
	},
	{
		name = "Zombies", one = "zombie", title = "ZOMBIE HORDE",
		looks = {
			Aphid = { name = "Zombie Kid", color = rgb(120, 170, 110), shape = "Block", extra = "arms" },
			Beetle = { name = "Big Zombie", color = rgb(70, 110, 80), shape = "Block", extra = "arms" },
			Locust = { name = "Zombie Runner", color = rgb(150, 190, 120), shape = "Block", extra = "arms" },
			Hornet = { name = "Zombie Bat", color = rgb(110, 70, 140), shape = "Ball", extra = "ears" },
		},
	},
	{
		name = "Sharks", one = "shark", title = "SHARK ATTACK",
		looks = {
			Aphid = { name = "Baby Shark", color = rgb(130, 170, 200), shape = "Ball", extra = "fin" },
			Beetle = { name = "Hammerhead", color = rgb(80, 100, 125), shape = "Ball", extra = "fin" },
			Locust = { name = "Speedy Shark", color = rgb(90, 150, 210), shape = "Ball", extra = "fin" },
			Hornet = { name = "Flying Shark", color = rgb(200, 220, 235), shape = "Ball", extra = "fin" },
		},
	},
	{
		name = "Lions", one = "lion", title = "LION STAMPEDE",
		looks = {
			Aphid = { name = "Lion Cub", color = rgb(235, 190, 110), shape = "Ball", extra = "ears" },
			Beetle = { name = "Big Lion", color = rgb(200, 130, 50), shape = "Ball", extra = "ears" },
			Locust = { name = "Cheetah", color = rgb(245, 205, 90), shape = "Ball", extra = "ears" },
			Hornet = { name = "Winged Lion", color = rgb(250, 230, 170), shape = "Ball", extra = "ears" },
		},
	},
	{
		name = "UFOs", one = "UFO", title = "UFO INVASION",
		looks = {
			Aphid = { name = "Mini Saucer", color = rgb(170, 180, 195), shape = "Disc", extra = "dome" },
			Beetle = { name = "Mothership", color = rgb(95, 100, 120), shape = "Disc", extra = "dome" },
			Locust = { name = "Scout Saucer", color = rgb(120, 230, 160), shape = "Disc", extra = "dome" },
			Hornet = { name = "Alien Jet", color = rgb(190, 120, 255), shape = "Disc", extra = "dome" },
		},
	},
	{
		name = "Snowmen", one = "snowman", title = "ANGRY SNOWMEN",
		looks = {
			Aphid = { name = "Snowball", color = rgb(240, 245, 255), shape = "Ball" },
			Beetle = { name = "Giant Snowman", color = rgb(225, 235, 250), shape = "Ball", extra = "hat" },
			Locust = { name = "Sled Snowman", color = rgb(200, 225, 255), shape = "Ball", extra = "hat" },
			Hornet = { name = "Snow Owl Bandit", color = rgb(250, 250, 250), shape = "Ball", extra = "ears" },
		},
	},
	{
		name = "Dinos", one = "dino", title = "DINO STAMPEDE",
		looks = {
			Aphid = { name = "Mini Dino", color = rgb(130, 210, 110), shape = "Ball" },
			Beetle = { name = "Triceratops", color = rgb(70, 150, 160), shape = "Ball" },
			Locust = { name = "Raptor", color = rgb(235, 140, 60), shape = "Ball" },
			Hornet = { name = "Pterodactyl", color = rgb(170, 120, 190), shape = "Ball" },
		},
	},
}

-- Two robots per server, both parked at the front of the plaza.
-- Guardian Robot: everyone chips in Coins. When the pot is full it switches
-- on and defends EVERY garden for a while.
Bugs.GuardianGoal = 10000
Bugs.GuardianDonation = 500 -- Coins per tap
Bugs.GuardianSeconds = 10 * 60
Bugs.GuardianDamage = 4 -- per second, in each garden under attack
-- Personal Robot: works for one player at a time, at their garden. Very
-- expensive in Coins, or cheap with Robux (Products.Robot).
Bugs.PersonalCost = 250000
Bugs.PersonalSeconds = 15 * 60
Bugs.PersonalDamage = 8

-- Boss fights. One boss per attack theme. `pet` is the mini version of the
-- boss, a pet you can only get by helping beat that boss (see Pets.lua).
Bugs.Bosses = {
	Bugs = { name = "Bug Queen", pet = "Baby Queen Bug", crown = true },
	Zombies = { name = "Zombie King", pet = "Mini Zombie King", crown = true },
	Sharks = { name = "Mega Shark", pet = "Shark Pup" },
	Lions = { name = "Thunder Mane", pet = "Thunder Cub" },
	UFOs = { name = "UFO Mothership", pet = "Tiny UFO" },
	Snowmen = { name = "Abominable Snowman", pet = "Mini Yeti" },
	-- `kind`, `color` and `size` pick a special model instead of the theme's tank.
	-- The Boogie Man: a tall, lanky disco dancer with a mirror-ball head. He
	-- is not part of any attack theme and has no pet; everyone near the
	-- fight dances (see BossService and client/DanceFever.client.lua).
	Disco = { name = "Boogie Man", dance = true, color = rgb(150, 60, 220) },
	Dinos = { name = "Giant T-Rex", pet = "Baby T-Rex", kind = "Boss", color = rgb(90, 150, 70), size = 8 },
}
Bugs.DiscoTheme = { name = "Disco", looks = { Beetle = { name = "Boogie Man", color = rgb(150, 60, 220), shape = "Block" } } }
Bugs.BoogieEvery = 60 * 60 -- on days that are not boss days, the Boogie Man still visits this often
Bugs.BossFirstDelay = 5 * 60 -- after the server starts, on a boss day
Bugs.BossEvery = 30 * 60 -- seconds between bosses on a boss day
Bugs.BossSeconds = 180 -- the boss leaves after this long
Bugs.BossSize = 16 -- studs
Bugs.BossRange = 36 -- stand this close for your pets to fight it
Bugs.BossMinHp = 400
Bugs.BossHpPerPlayer = 300
Bugs.BossTapDamage = 3
Bugs.BossMeteorPercent = 0.1 -- a Meteor Shower removes this share of its health
Bugs.BossShells = 50 -- Bug Shells for everyone who helped win
Bugs.BossEscapeShells = 15 -- if it gets away
Bugs.BossPetChance = 0.15 -- free drop chance per win
Bugs.BossPetPity = 5 -- guaranteed by this many wins against the same boss

-- Garden fences, weakest to strongest. `cost` upgrades to that fence,
-- `repair` is the Coin price to fix it from fully broken, `laser` is the
-- damage per second it deals to anything chewing on it.
Bugs.Fences = {
	{ name = "Wood", hp = 40, cost = 0, repair = 50, color = rgb(150, 105, 65), material = Enum.Material.Wood },
	{ name = "Stone", hp = 120, cost = 2000, repair = 300, color = rgb(150, 150, 155), material = Enum.Material.Slate },
	{ name = "Steel", hp = 300, cost = 25000, repair = 2000, color = rgb(190, 200, 215), material = Enum.Material.Metal },
	{ name = "Laser", hp = 500, cost = 250000, repair = 10000, color = rgb(255, 50, 50), material = Enum.Material.Neon, laser = 1.5 },
} :: { any }
Bugs.FenceChew = 1 -- fence health each attacker chews off per second

-- Trophy jars: chance that a defeated attacker is caught in a jar.
Bugs.JarChance = 0.04

-- Weekend waves
Bugs.WaveEvery = 10 * 60 -- seconds between full swarms on Swarm Weekends
Bugs.RaidEvery = 20 * 60 -- seconds between small raids on weekdays
Bugs.RaidScale = 0.75 -- a weekday raid has about three quarters of the bugs of a weekend swarm
Bugs.MinWaveGap = 3 * 60 -- with many players, waves never come faster than this
Bugs.MegaEvery = 4 -- every 4th attack is a MEGA SWARM on every garden at once
Bugs.MegaShellMultiplier = 2 -- Bug Shells are doubled during a MEGA SWARM
Bugs.PerfectBonus = 10 -- extra Bug Shells when no plant gets eaten
Bugs.FirstWaveDelay = 3 * 60 -- after the server starts
Bugs.WaveLength = 180 -- bugs leave after this long
-- Mac, 2026-12-22: swarms were no threat. None of this touches the opening attack.
Bugs.WaveHpScale = 6 -- swarm bugs are tougher than tutorial bugs
Bugs.HpPerLevel = 0.1 -- and tougher still for each level the garden's owner has gained...
Bugs.HpLevelCap = 50 -- ...up to this level
Bugs.WaveSpeedScale = 1.2 -- swarm bugs move faster (the fastest stays just under a player's 16)
Bugs.BiteRange = 6 -- studs, measured along the ground
Bugs.BiteMax = 12 -- most damage per second one player can take, however many bugs are on them
Bugs.BiteStart = 0.5 -- bites do half damage in a Level 1 player's garden...
Bugs.BitePerLevel = 0.05 -- ...and reach full strength at Level 11
Bugs.BiteGrace = 8 -- seconds of safety after a respawn
Bugs.HuntRange = 45 -- bugs chase players this close to the middle of the garden
Bugs.Wave = { Aphid = 10, Beetle = 4, Locust = 3, Hornet = 2 }
Bugs.MinEatLimit = 3 -- a wave can always eat up to this many plants...
Bugs.EatShare = 0.5 -- ...or this share of what was planted when it began, if that is more
Bugs.SafeRarities = { Legendary = true, Mythic = true } -- never eaten
Bugs.EatSeconds = 3.5
Bugs.ClickDamage = 2

-- Teamwork
-- Mac, 2026-12-21: players and pets must get close to attackers to hit them.
Bugs.PetRange = 22 -- studs from a pet to the attacker it can hit
Bugs.TapRange = 24 -- studs from a player to an attacker they can tap
Bugs.HelpRange = 60 -- studs from a garden's center for your pets to fight there
Bugs.HelpReward = 100 -- Coins for each garden you helped defend

-- First-time invasion (the opening). These bugs never eat anything.
Bugs.TutorialAfterHarvest = 2.5 -- seconds between the first harvest and the bugs
Bugs.TutorialMaxWait = 30 -- the bugs come this long after joining even with no harvest
Bugs.TutorialDistance = 34 -- studs from the middle of the garden: close, so they arrive at once
Bugs.TutorialSpawnEvery = 3
Bugs.TutorialSpawnCount = 4
Bugs.TutorialMaxBugs = 40
Bugs.TutorialAutoRescue = 75 -- seconds until a free rescue if the player does nothing
Bugs.TutorialReward = 150 -- Coins

-- Attackers that only appear during a holiday event (see Holidays.lua). They
-- are not in the normal rotation and have no trophy jars.
Bugs.HolidayThemes = {
	Hearts = {
		name = "Hearts", one = "heart", title = "HEART SWARM", holiday = true,
		looks = {
			Aphid = { name = "Lovebug", color = rgb(255, 130, 180), shape = "Ball" },
			Beetle = { name = "Big Heart", color = rgb(230, 40, 80), shape = "Ball" },
			Locust = { name = "Speedy Heart", color = rgb(255, 90, 140), shape = "Ball" },
			Hornet = { name = "Cupid Heart", color = rgb(255, 200, 220), shape = "Ball" },
		},
	},
	Ghosts = {
		name = "Ghosts", one = "ghost", title = "GHOST PARADE", holiday = true,
		looks = {
			Aphid = { name = "Tiny Ghost", color = rgb(240, 240, 255), shape = "Ball" },
			Beetle = { name = "Pumpkin Brute", color = rgb(255, 130, 20), shape = "Ball" },
			Locust = { name = "Zoomy Ghost", color = rgb(200, 220, 255), shape = "Ball" },
			Hornet = { name = "Bat", color = rgb(90, 60, 130), shape = "Ball", extra = "ears" },
		},
	},
}

-- Water blaster: every player holds one and it sprays the nearest attacker
-- by itself, twice a second. Upgrades cost Coins only.
Bugs.BlasterTick = 0.5
Bugs.Blasters = {
	{ name = "Water Blaster", cost = 0, damage = 1, range = 24, color = Color3.fromRGB(60, 160, 255) },
	{ name = "Super Soaker", cost = 1500, damage = 2, range = 28, color = Color3.fromRGB(70, 220, 110) },
	{ name = "Hydro Cannon", cost = 20000, damage = 4, range = 32, color = Color3.fromRGB(255, 150, 40) },
	{ name = "Tsunami Blaster", cost = 200000, damage = 8, range = 36, color = Color3.fromRGB(200, 90, 255) },
}

-- Confetti Blaster: a toy party cannon. Short range, wide burst that hits
-- several attackers at once, then a short reload. Bought once with Coins
-- or Robux (Products.ConfettiBlaster), and included in the Starter Pack;
-- the player switches between it and the water blaster in the Shop.
Bugs.Confetti = { name = "Confetti Blaster", cost = 50000, damage = 3, range = 15, targets = 5, reload = 1.5 }

-- Snowballs: free for everyone. Thrown by themselves at the nearest attacker:
-- slower than the water blaster but each one hits harder and reaches further.
Bugs.Snowball = { name = "Snowballs", damage = 3, range = 34, reload = 1.2 }

return Bugs
