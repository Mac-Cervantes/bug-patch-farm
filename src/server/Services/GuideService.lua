-- Works out the single next thing a player should do, in plain words, and
-- where in the world to point the arrow. Sent to the client with each state.

local GuideService = {}

local DataService, PlotService, BugService

local function standPosition(name)
	local model = workspace:FindFirstChild(name)
	local counter = model and model:FindFirstChild("Counter")
	return counter and (counter.Position + Vector3.new(0, 0, 5))
end

local function eggPosition()
	return standPosition("PetRancher")
end

local function seedCount(data)
	local total = 0
	for _, count in data.seeds do
		total += count
	end
	return total
end

-- A player who has harvested a few crops and sold at least once knows the
-- routine. The client then hides the arrow unless they stand still a while.
local function knowsRoutine(data)
	return data.stats.harvested >= 5 and data.stats.earned > 0
end

local function nextStep(player, data)
	local swarm = BugService.view(player)
	if swarm.tutorial then
		return { text = "Tap the orange FREE METEOR SHOWER button on the right!", always = true }
	elseif swarm.active then
		return { text = "Bugs! Tap them to squash them, or use a Meteor Shower.", always = true }
	end

	local tiles = PlotService.guideTiles(player)
	local seeds = seedCount(data)
	local bag = #data.backpack
	local pets = data.pets and #data.pets or 0
	local market = standPosition("Market")
	local shop = standPosition("SeedShop")

	if bag >= PlotService.backpackSize(player) then
		return { text = "Your bag is full! Follow the arrow to the Market and tap Sell.", target = market }
	elseif tiles.ripe and tiles.first then
		return { text = "Wow, it's glowing! Tap Harvest!", target = tiles.ripe }
	elseif tiles.ripe then
		return { text = "A plant is ready! Follow the arrow and tap Harvest.", target = tiles.ripe }
	elseif seeds > 0 and tiles.empty and data.stats.harvested == 0 and not data.tutorialDone then
		return { text = "Tap Plant to grow your first Carrot!", target = tiles.empty }
	elseif seeds > 0 and tiles.empty then
		return { text = "Follow the arrow to the empty soil and tap Plant.", target = tiles.empty }
	elseif bag > 0 and not tiles.growing then
		return { text = "Follow the arrow to the Market and tap Sell to get Coins.", target = market }
	elseif tiles.buy and tiles.buyCost and data.coins >= tiles.buyCost and not tiles.empty then
		return { text = "You can afford more soil! Follow the arrow to the gold tile and tap Buy.", target = tiles.buy }
	elseif pets == 0 and data.coins >= 1000 then
		return { text = "You can afford a pet! Follow the arrow to Rancher Roy.", target = eggPosition("Garden Egg") }
	elseif seeds == 0 and tiles.empty and data.coins >= 10 then
		return { text = "Out of seeds. Follow the arrow to the Seed Shop and buy more.", target = shop }
	elseif bag > 0 then
		return { text = "Follow the arrow to the Market and tap Sell to get Coins.", target = market }
	elseif tiles.growing and tiles.first then
		return { text = "Watch it grow! Ready in a few seconds..." }
	elseif tiles.growing then
		-- Nothing to tap yet, so no arrow: it only ever points at something you can use.
		return { text = "Your plants are growing. Wait for the sparkles, then harvest!" }
	elseif pets > 0 and data.coins >= 10000 and next(data.powerIndex or {}) == nil then
		return { text = "Give your pet a Power! Follow the arrow to Rancher Roy.", target = eggPosition("Power Capsule") }
	end
	return { text = "Buy seeds at the Seed Shop and keep growing!", target = shop }
end

function GuideService.get(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	local guide = nextStep(player, data)
	guide.experienced = knowsRoutine(data)
	return guide
end

function GuideService.start(deps, plotService, bugService)
	DataService = deps.DataService
	PlotService = plotService
	BugService = bugService
end

return GuideService
