--!strict
-- Swarm bugs and wave tuning.

local Bugs = {}

Bugs.Types = {
	Aphid = { hp = 1, speed = 9, size = 1.6, color = Color3.fromRGB(140, 220, 80), shells = 1 },
	Beetle = { hp = 3, speed = 6, size = 2.6, color = Color3.fromRGB(60, 40, 30), shells = 3 },
	Locust = { hp = 2, speed = 13, size = 2.0, color = Color3.fromRGB(200, 170, 60), shells = 4 },
	Hornet = { hp = 4, speed = 8, size = 2.0, color = Color3.fromRGB(255, 200, 0), shells = 6, flying = true },
}

-- Weekend waves
Bugs.WaveEvery = 10 * 60 -- seconds between full swarms on Swarm Weekends
Bugs.RaidEvery = 20 * 60 -- seconds between small raids on weekdays
Bugs.RaidScale = 0.5 -- a weekday raid has half the bugs of a weekend swarm
Bugs.MinWaveGap = 3 * 60 -- with many players, waves never come faster than this
Bugs.MegaEvery = 4 -- every 4th attack is a MEGA SWARM on every garden at once
Bugs.MegaShellMultiplier = 2 -- Bug Shells are doubled during a MEGA SWARM
Bugs.PerfectBonus = 10 -- extra Bug Shells when no plant gets eaten
Bugs.FirstWaveDelay = 3 * 60 -- after the server starts
Bugs.WaveLength = 180 -- bugs leave after this long
Bugs.WaveHpScale = 4 -- weekend bugs are tougher than tutorial bugs
Bugs.Wave = { Aphid = 10, Beetle = 4, Locust = 3, Hornet = 2 }
Bugs.MaxEatenPerWave = 3 -- plants a plot can lose per wave
Bugs.SafeRarities = { Legendary = true, Mythic = true } -- never eaten
Bugs.EatSeconds = 5
Bugs.ClickDamage = 2

-- Teamwork
Bugs.HelpRange = 60 -- studs from a garden's center for your pets to fight there
Bugs.HelpReward = 250 -- Coins for each garden you helped defend

-- First-time invasion (the opening). These bugs never eat anything.
Bugs.TutorialDelay = 8 -- seconds after joining
Bugs.TutorialSpawnEvery = 3
Bugs.TutorialSpawnCount = 4
Bugs.TutorialMaxBugs = 40
Bugs.TutorialAutoRescue = 75 -- seconds until a free rescue if the player does nothing
Bugs.TutorialReward = 150 -- Coins

return Bugs
