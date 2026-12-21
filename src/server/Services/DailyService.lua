-- Daily login calendar and daily quests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Daily = require(ReplicatedStorage.Shared.Daily)
local Seeds = require(ReplicatedStorage.Shared.Seeds)

local DailyService = {}

local DataService, PetService, onChanged, notify

local function today()
	return Daily.dayNumber(os.time())
end

local function tierFor(data)
	local earned = data.stats and data.stats.earned or 0
	if earned < 5000 then
		return 1
	elseif earned < 100000 then
		return 2
	elseif earned < 2000000 then
		return 3
	end
	return 4
end

local function ensure(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	data.daily = data.daily or { loginDay = 0, streak = 0, questDay = 0, quests = {}, bonusClaimed = false }
	local d = data.daily
	local day = today()
	if d.questDay ~= day then
		-- Same quests for a player all day, new ones tomorrow.
		local rng = Random.new(day * 7919 + player.UserId % 100000)
		local pool = table.clone(Daily.QuestTemplates)
		local tier = tierFor(data)
		d.quests = {}
		for _ = 1, Daily.QuestsPerDay do
			local t = table.remove(pool, rng:NextInteger(1, #pool))
			table.insert(d.quests, {
				kind = t.kind,
				text = (t.amounts[tier] == 1 and t.one) or t.text:format(t.amounts[tier]),
				goal = t.amounts[tier],
				reward = t.reward[tier],
				progress = 0,
				claimed = false,
			})
		end
		d.questDay = day
		d.bonusClaimed = false
	end
	return data, d
end

local function grant(player, data, reward)
	if reward.coins then
		data.coins += reward.coins
	end
	for name, count in reward.seeds or {} do
		data.seeds[name] = (data.seeds[name] or 0) + count
	end
	if reward.capsule then
		local ok, result = PetService.hatch(player, reward.capsule, true)
		if ok then
			notify(player, ("You got the %s Power %s!"):format(result.rarity, result.name), Seeds.RarityColors[result.rarity])
		end
	end
	if reward.egg then
		local ok, result = PetService.hatch(player, reward.egg, true)
		if ok then
			notify(player, ("You hatched a %s%s %s!"):format(result.shiny and "SHINY " or "", result.rarity, result.name), Seeds.RarityColors[result.rarity])
		elseif result then
			notify(player, tostring(result), Color3.fromRGB(255, 120, 120))
		end
	end
end

function DailyService.view(player)
	local data, d = ensure(player)
	if not data then
		return nil
	end
	local quests = {}
	for i, q in d.quests do
		quests[i] = { text = q.text, goal = q.goal, progress = math.min(q.progress, q.goal), reward = q.reward, claimed = q.claimed }
	end
	local nextIndex = d.streak % #Daily.LoginRewards + 1
	local secondsLeft = (today() + 1) * 86400 - os.time()
	return {
		canClaimLogin = d.loginDay < today(),
		loginIndex = nextIndex, -- which calendar day is next to claim
		streak = d.streak,
		quests = quests,
		bonusClaimed = d.bonusClaimed,
		resetsIn = secondsLeft,
	}
end

function DailyService.claimLogin(player)
	local data, d = ensure(player)
	if not data or d.loginDay >= today() then
		return false
	end
	local reward = Daily.LoginRewards[d.streak % #Daily.LoginRewards + 1]
	d.loginDay = today()
	d.streak += 1
	grant(player, data, reward)
	notify(player, ("Day %d reward: %s"):format((d.streak - 1) % #Daily.LoginRewards + 1, reward.label), Color3.fromRGB(255, 215, 0))
	onChanged(player)
	return true
end

function DailyService.claimQuest(player, index)
	local data, d = ensure(player)
	local q = data and typeof(index) == "number" and d.quests[index]
	if not q or q.claimed or q.progress < q.goal then
		return false
	end
	q.claimed = true
	data.coins += q.reward
	notify(player, ("Quest done! +%d Coins"):format(q.reward), Color3.fromRGB(255, 215, 0))
	local all = true
	for _, other in d.quests do
		all = all and other.claimed
	end
	if all and not d.bonusClaimed then
		d.bonusClaimed = true
		notify(player, "All daily quests done! Bonus: " .. Daily.AllQuestsBonus.label, Color3.fromRGB(255, 215, 0))
		grant(player, data, Daily.AllQuestsBonus)
	end
	onChanged(player)
	return true
end

-- Called by other services when the player does something.
function DailyService.track(player, kind, amount)
	local data, d = ensure(player)
	if not data then
		return
	end
	local changed = false
	for _, q in d.quests do
		if q.kind == kind and not q.claimed and q.progress < q.goal then
			q.progress = math.min(q.goal, q.progress + (amount or 1))
			changed = true
			if q.progress >= q.goal then
				notify(player, "Quest complete: " .. q.text .. ". Claim it in the Daily menu!", Color3.fromRGB(150, 255, 150))
			end
		end
	end
	if changed then
		onChanged(player)
	end
end

function DailyService.addPlayer(player)
	local data, d = ensure(player)
	-- Brand new players get to play first; the Daily button shows a red dot later.
	if d and data.tutorialDone and d.loginDay < today() then
		notify(player, "Your daily reward is ready! Open the Daily menu.", Color3.fromRGB(255, 215, 0))
	end
end

function DailyService.start(deps, petService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PetService = petService

	-- Refresh everyone's quests when the day rolls over.
	task.spawn(function()
		local lastDay = today()
		while true do
			task.wait(30)
			if today() ~= lastDay then
				lastDay = today()
				for _, player in game:GetService("Players"):GetPlayers() do
					ensure(player)
					onChanged(player)
					notify(player, "New day! New quests and a daily reward are ready.", Color3.fromRGB(255, 215, 0))
				end
			end
		end
	end)
end

return DailyService
