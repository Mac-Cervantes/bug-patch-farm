-- Tells Roblox how far each new player gets, so the steps show as a chart
-- under Creator Dashboard > Analytics > Funnels (the onboarding funnel).
--   * Each step is sent once per player, in order. The save remembers the
--     last step sent (data.funnel), so a player who comes back carries on.
--   * Players who had already played before the funnel existed are left out,
--     because their early steps were never seen.
--   * It only watches the save. It never changes Coins, crops or anything else,
--     and an error while reporting can never reach the rest of the game.

local AnalyticsService = game:GetService("AnalyticsService")

local FunnelService = {}

local CHECK_EVERY = 1 -- seconds between looks at a player's save
local SKIPPED = 99 -- an old player, never reported

local DataService, BugService, startingSoil

-- In the order a new player meets them. Do not reorder or rename steps once
-- they are live: Roblox draws the chart from the step numbers and names.
local STEPS = {
	{ name = "Joined", done = function()
		return true
	end },
	{ name = "Planted first seed", done = function(data)
		return next(data.tiles) ~= nil or data.stats.harvested > 0
	end },
	{ name = "First harvest", done = function(data)
		return data.stats.harvested > 0
	end },
	{ name = "Bugs arrived", done = function(data, player)
		return data.tutorialDone == true or BugService.view(player).tutorial == true
	end },
	{ name = "Beat first attack", done = function(data)
		return data.tutorialDone == true
	end },
	{ name = "Sold crops", done = function(data)
		return data.stats.earned > 0
	end },
	{ name = "Bought second soil tile", done = function(data)
		return (data.soil or 0) > startingSoil
	end },
	{ name = "Got first pet", done = function(data)
		return data.pets ~= nil and #data.pets > 0
	end },
	{ name = "Harvested 10 crops", done = function(data)
		return data.stats.harvested >= 10
	end },
	{ name = "Harvested 30 crops", done = function(data)
		return data.stats.harvested >= 30
	end },
}

local function send(player, step)
	local ok, problem = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, STEPS[step].name)
	end)
	if not ok then
		warn("[FunnelService] " .. tostring(problem))
	end
end

-- Sends every step that has been reached since the last look. Returns true
-- once there is nothing more to report for this player.
function FunnelService.check(player)
	local data = DataService.get(player)
	if not data then
		return true
	end
	if data.funnel == nil then
		if data.tutorialDone or data.stats.harvested > 0 then
			data.funnel = SKIPPED
		else
			data.funnel = 0
		end
	end
	while data.funnel < #STEPS do
		local step = data.funnel + 1
		local ok, reached = pcall(STEPS[step].done, data, player)
		if not ok or not reached then
			return false
		end
		data.funnel = step
		send(player, step)
	end
	return true
end

function FunnelService.addPlayer(player)
	task.spawn(function()
		while player.Parent and not FunnelService.check(player) do
			task.wait(CHECK_EVERY)
		end
	end)
end

function FunnelService.start(deps, bugService, config)
	DataService = deps.DataService
	BugService = bugService
	startingSoil = config.StartingSoil
end

return FunnelService
