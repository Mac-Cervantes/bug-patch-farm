-- A friendly "Having fun? Tap 👍 on the game page!" popup after a happy
-- moment (winning a swarm defence, hatching a Rare or better pet).
-- No reward is given for liking. At most once a day per player, never in the
-- first five minutes of a visit and never while their garden is under attack.

local Players = game:GetService("Players")

local RatingService = {}

local WARM_UP = 5 * 60 -- seconds in the server before the popup may show
local DELAY = 6 -- lets the win or hatch moment finish first
local GOOD_RARITIES = { Rare = true, Epic = true, Legendary = true, Mythic = true }

local DataService, prompt, busy
local joined = {} -- [player] = os.clock() when they arrived
local pending = {} -- [player] = true while a popup is on its way

local function today()
	return os.date("!%Y-%m-%d")
end

function RatingService.start(deps, promptRemote, isBusy)
	DataService = deps.DataService
	prompt = promptRemote
	busy = isBusy
end

function RatingService.addPlayer(player)
	joined[player] = os.clock()
end

function RatingService.removePlayer(player)
	joined[player] = nil
	pending[player] = nil
end

local function allowed(player)
	local data = DataService.get(player)
	local since = joined[player]
	if not data or not since or player.Parent ~= Players then
		return false
	end
	if os.clock() - since < WARM_UP or data.rateDay == today() then
		return false
	end
	return not busy(player)
end

-- Called after a happy moment.
function RatingService.moment(player)
	if pending[player] or not allowed(player) then
		return
	end
	pending[player] = true
	task.delay(DELAY, function()
		pending[player] = nil
		if not allowed(player) then
			return
		end
		DataService.get(player).rateDay = today()
		prompt:FireClient(player)
	end)
end

function RatingService.hatched(player, rarity)
	if GOOD_RARITIES[rarity] then
		RatingService.moment(player)
	end
end

return RatingService
