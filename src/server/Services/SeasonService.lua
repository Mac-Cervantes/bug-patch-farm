-- The Winter Pass (see shared/Season.lua). Playing earns pass XP; each tier
-- hands over its free reward straight away, and its premium reward too if
-- the player owns Premium. Buying Premium later pays out every premium tier
-- already reached, so nothing is ever missed by buying late.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Season = require(ReplicatedStorage.Shared.Season)

local SeasonService = {}

local DataService, onChanged, notify, PetService, BugService, CosmeticsService

local FROST = Color3.fromRGB(150, 225, 255)

-- Returns the player's pass for the season running now, or nil when no
-- season is on. A pass left over from an older season is started fresh.
local function pass(data)
	local id = Season.current(os.time())
	if not id then
		return nil
	end
	local s = data.season
	if not s or s.id ~= id then
		s = { id = id, xp = 0, tier = 0, paidTier = 0, premium = false }
		data.season = s
	end
	if data.passCredit then -- bought just as the last season ended
		data.passCredit = nil
		s.premium = true
	end
	return s
end

local function give(player, data, reward)
	local k = reward.kind
	if k == "coins" then
		data.coins += reward.amount
	elseif k == "seeds" then
		data.seeds[reward.name] = (data.seeds[reward.name] or 0) + reward.amount
	elseif k == "meteors" then
		BugService.grantMeteors(player, reward.amount)
	elseif k == "shells" then
		data.bugShells = (data.bugShells or 0) + reward.amount
	elseif k == "robot" then
		for _ = 1, reward.amount do
			BugService.grantRobotPass(player)
		end
	elseif k == "pet" then
		PetService.grantPet(player, reward.name, reward.ability)
	elseif k == "power" then
		PetService.grantPower(player, reward.name)
	elseif k == "wear" then
		CosmeticsService.grantWear(player, reward.name, true)
	elseif k == "skin" then
		CosmeticsService.grantSkin(player, reward.name)
	elseif k == "egg" then
		PetService.hatch(player, reward.name, true, true)
	end
end

-- Pays out every premium reward up to the tier the player has reached.
local function payPremium(player, data, s)
	local got = {}
	while s.premium and s.paidTier < s.tier do
		s.paidTier += 1
		local reward = Season.Tiers[s.paidTier].premium
		give(player, data, reward)
		table.insert(got, Season.describe(reward))
	end
	return got
end

function SeasonService.track(player, kind, amount)
	local data = DataService.get(player)
	local per = GameConfig.Levels.Xp[kind]
	local s = data and pass(data)
	if not s or not per or s.tier >= #Season.Tiers then
		return
	end
	local gained = per * (amount or 1)
	if kind == "sell" then
		gained = math.min(GameConfig.Levels.SellXpMax, per * math.sqrt(amount or 0))
	end
	s.xp += gained
	while s.xp >= Season.XpPerTier and s.tier < #Season.Tiers do
		s.xp -= Season.XpPerTier
		s.tier += 1
		local reward = Season.Tiers[s.tier].free
		give(player, data, reward)
		local text = Season.describe(reward)
		for _, extra in payPremium(player, data, s) do
			text ..= "  +  " .. extra
		end
		notify(player, ("%s Tier %d!  %s"):format(Season.Name, s.tier, text), FROST, true)
	end
	if s.tier >= #Season.Tiers then
		s.xp = 0
	end
	onChanged(player)
end

-- Called by StoreService when the Premium purchase goes through.
function SeasonService.grantPremium(player)
	local data = DataService.get(player)
	if not data then
		error("no data")
	end
	local s = pass(data)
	if not s then
		data.passCredit = true -- kept for the next season
		notify(player, "Premium saved for the next season pass!", FROST, true)
		return
	end
	s.premium = true
	local got = payPremium(player, data, s)
	notify(player, #got > 0 and ("Premium unlocked! You got %d premium rewards."):format(#got) or "Premium unlocked! Play to earn your premium rewards.", Color3.fromRGB(255, 215, 0), true)
	onChanged(player)
end

function SeasonService.view(player)
	local data = DataService.get(player)
	local s = data and pass(data)
	if not s then
		return { active = false }
	end
	return {
		active = true,
		tier = s.tier,
		xp = math.floor(s.xp),
		need = Season.XpPerTier,
		premium = s.premium,
		daysLeft = Season.daysLeft(os.time()),
	}
end

function SeasonService.start(deps, petService, bugService, cosmeticsService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PetService = petService
	BugService = bugService
	CosmeticsService = cosmeticsService
end

return SeasonService
