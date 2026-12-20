-- The season pass: a new pass every calendar month (UTC). December's is the
-- Winter Pass; the other months share the monthly pass below. Every tier has
-- one free reward and one premium reward. Rewards are fixed and listed in
-- the Shop before buying; nothing on the premium track is random. Pass XP
-- only comes from playing, the same way level XP does.

local Season = {}

Season.XpPerTier = 120
-- A looks-only reward the player already owns pays this many Coins instead.
Season.DuplicateCoins = 5000

-- Reward kinds: coins, seeds, meteors, shells, robot, pet, power, wear, skin,
-- egg (free track only: a free egg is not a purchase).
local WINTER = {
	{ free = { kind = "coins", amount = 500 }, premium = { kind = "wear", name = "Santa Hat" } },
	{ free = { kind = "seeds", name = "Corn", amount = 5 }, premium = { kind = "coins", amount = 2500 } },
	{ free = { kind = "meteors", amount = 1 }, premium = { kind = "seeds", name = "Pumpkin", amount = 3 } },
	{ free = { kind = "shells", amount = 25 }, premium = { kind = "pet", name = "Penguin", ability = "Lucky" } },
	{ free = { kind = "wear", name = "Elf Hat" }, premium = { kind = "power", name = "Freeze Beam" } },
	{ free = { kind = "seeds", name = "Pumpkin", amount = 2 }, premium = { kind = "meteors", amount = 2 } },
	{ free = { kind = "coins", amount = 2500 }, premium = { kind = "wear", name = "Reindeer Antlers" } },
	{ free = { kind = "egg", name = "Farm Egg" }, premium = { kind = "robot", amount = 2 } },
	{ free = { kind = "shells", amount = 50 }, premium = { kind = "seeds", name = "Glow Mushroom", amount = 2 } },
	{ free = { kind = "seeds", name = "Glow Mushroom", amount = 1 }, premium = { kind = "pet", name = "Arctic Fox", ability = "Speedy" } },
	{ free = { kind = "coins", amount = 10000 }, premium = { kind = "pet", name = "Polar Bear", ability = "Speedy" } },
	{ free = { kind = "wear", name = "Winter Scarf" }, premium = { kind = "skin", name = "Gingerbread" } },
}

local MONTHLY = {
	{ free = { kind = "coins", amount = 500 }, premium = { kind = "wear", name = "Wizard Hat" } },
	{ free = { kind = "seeds", name = "Tomato", amount = 5 }, premium = { kind = "coins", amount = 2500 } },
	{ free = { kind = "meteors", amount = 1 }, premium = { kind = "seeds", name = "Watermelon", amount = 3 } },
	{ free = { kind = "shells", amount = 25 }, premium = { kind = "pet", name = "Puppy", ability = "Lucky" } },
	{ free = { kind = "wear", name = "Top Hat" }, premium = { kind = "power", name = "Fire Breath" } },
	{ free = { kind = "seeds", name = "Watermelon", amount = 2 }, premium = { kind = "meteors", amount = 2 } },
	{ free = { kind = "coins", amount = 2500 }, premium = { kind = "wear", name = "Halo" } },
	{ free = { kind = "egg", name = "Farm Egg" }, premium = { kind = "robot", amount = 2 } },
	{ free = { kind = "shells", amount = 50 }, premium = { kind = "seeds", name = "Dragon Pepper", amount = 2 } },
	{ free = { kind = "seeds", name = "Dragon Pepper", amount = 1 }, premium = { kind = "coins", amount = 25000 } },
	{ free = { kind = "coins", amount = 10000 }, premium = { kind = "seeds", name = "Moonflower", amount = 1 } },
	{ free = { kind = "wear", name = "Bow Tie" }, premium = { kind = "skin", name = "Royal" } },
}

local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local ICON = { coins = "🪙", seeds = "🌱", meteors = "☄️", shells = "🐚", robot = "🤖", pet = "🐾", power = "⚡", wear = "🎩", skin = "🏡", egg = "🥚" }

local function commas(n)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function Season.describe(reward)
	local icon = ICON[reward.kind] or ""
	local k = reward.kind
	if k == "coins" then
		return ("%s %s Coins"):format(icon, commas(reward.amount))
	elseif k == "seeds" then
		return ("%s %d %s"):format(icon, reward.amount, reward.name)
	elseif k == "meteors" then
		return ("%s %d Meteor"):format(icon, reward.amount)
	elseif k == "shells" then
		return ("%s %d Shells"):format(icon, reward.amount)
	elseif k == "robot" then
		return ("%s Robot %d min"):format(icon, reward.amount * 15)
	elseif k == "skin" then
		return ("%s %s Garden"):format(icon, reward.name)
	end
	return ("%s %s"):format(icon, reward.name)
end

-- The pass running at `now`: its id ("2026-12"), name, icon, the key of its
-- Premium product in Products, its tiers, and the whole days left (the last
-- day counts as 1).
function Season.info(now)
	local t = os.date("!*t", now)
	local days = DAYS[t.month]
	if t.month == 2 and t.year % 4 == 0 and (t.year % 100 ~= 0 or t.year % 400 == 0) then
		days = 29
	end
	local winter = t.month == 12
	return {
		id = ("%d-%02d"):format(t.year, t.month),
		name = winter and "Winter Pass" or (MONTHS[t.month] .. " Pass"),
		icon = winter and "❄" or "🎟",
		product = winter and "WinterPass" or "SeasonPass",
		tiers = winter and WINTER or MONTHLY,
		daysLeft = days - t.day + 1,
	}
end

return Season
