-- The Winter Pass: a season pass that runs for the month of December (UTC).
-- Every tier has one free reward and one premium reward. Rewards are fixed
-- and listed in the Shop before buying; nothing on the premium track is
-- random. Pass XP only comes from playing, the same way level XP does.

local Season = {}

Season.Name = "Winter Pass"
Season.XpPerTier = 120
Season.Product = "WinterPass" -- key in Products

-- Reward kinds: coins, seeds, meteors, shells, robot, pet, power, wear, skin,
-- egg (free track only: a free egg is not a purchase).
Season.Tiers = {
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

-- The id of the season running at `now` ("2026-12"), or nil outside December.
function Season.current(now)
	local t = os.date("!*t", now)
	if t.month == 12 then
		return ("%d-12"):format(t.year)
	end
	return nil
end

-- Whole days left in the season (the last day counts as 1).
function Season.daysLeft(now)
	local t = os.date("!*t", now)
	return t.month == 12 and (32 - t.day) or 0
end

return Season
