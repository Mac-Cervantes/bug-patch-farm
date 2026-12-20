-- Robux purchases and rewarded ads.
-- Everything sold here has fixed contents (no random rolls), so no odds
-- screen is needed. Purchases always go through Roblox's own confirm prompt.

local MarketplaceService = game:GetService("MarketplaceService")
local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)

local StoreService = {}

local DataService, PetService, BugService, PlotService, onChanged, notify
local randomRestricted = {} -- [Player] = true/false once Roblox has told us
local offerRemote

local grants = {}

grants[Products.MeteorShower] = function(player)
	BugService.grantMeteors(player, 1)
	notify(player, "You got a Meteor Shower!", Color3.fromRGB(255, 160, 60))
end

-- Fixed reward: one 15-minute shift of the Personal Robot. If the robot is
-- busy with someone else the pass is kept and used as soon as it is free.
grants[Products.Robot] = function(player)
	BugService.grantRobotPass(player)
end

grants[Products.StarterPack] = function(player, data)
	local pack = Products.StarterPackContents
	data.coins += pack.coins
	for name, count in pack.seeds do
		data.seeds[name] = (data.seeds[name] or 0) + count
	end
	PetService.grantPet(player, pack.pet)
	PetService.grantPower(player, pack.power)
	BugService.grantMeteors(player, pack.meteors)
	data.starterBought = true
	notify(player, "Starter Pack unlocked! Check your Pets menu to give your Bee its Laser Eyes.", Color3.fromRGB(255, 215, 0), true)
end

-- Timed boosts. data.boosts[kind] is the os.time() it runs out, so a boost
-- keeps counting (and is not lost) if the player leaves and comes back.
for _, key in { "GrowBoost", "CoinBoost", "LuckBoost" } do
	local product = Products[key]
	grants[product] = function(player, data)
		data.boosts = data.boosts or {}
		local now = os.time()
		data.boosts[product.boost] = math.max(data.boosts[product.boost] or 0, now) + product.seconds
		notify(player, ("%s is on for %d minutes!"):format(product.name, product.seconds // 60), Color3.fromRGB(255, 215, 0), true)
	end
end

grants[Products.InstantGrow] = function(player)
	local count = PlotService.finishAll(player)
	notify(player, ("Instant Grow! %d plants are ready to harvest."):format(count), Color3.fromRGB(120, 255, 120), true)
end

-- Which boosts a player has running right now.
function StoreService.activeBoosts(player)
	local data = DataService.get(player)
	local boosts = data and data.boosts or {}
	local now = os.time()
	return {
		grow = (boosts.grow or 0) > now,
		coins = (boosts.coins or 0) > now,
		luck = (boosts.luck or 0) > now,
	}
end

local function productFor(id)
	for _, product in Products do
		if typeof(product) == "table" and product.id and product.id ~= 0 and product.id == id then
			return product
		end
	end
	return nil
end

local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and DataService.get(player)
	local product = productFor(receipt.ProductId)
	if not player or not data or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Never grant the same receipt twice.
	data.receipts = data.receipts or {}
	if table.find(data.receipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local ok, err = pcall(grants[product], player, data)
	if not ok then
		warn("[StoreService] Grant failed:", err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(data.receipts, receipt.PurchaseId)
	while #data.receipts > 50 do
		table.remove(data.receipts, 1)
	end
	onChanged(player)
	DataService.save(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Optional rewarded ad for one Meteor Shower. The player must tap the
-- button themselves; bugs are paused while the ad plays. Roblox grants the
-- reward through processReceipt when the ad finishes.
function StoreService.watchAd(player)
	if Products.MeteorShower.id == 0 then
		return false
	end
	BugService.setPaused(player, true)
	local ok, result = pcall(function()
		local reward = AdService:CreateAdRewardFromDevProductId(Products.MeteorShower.id)
		return AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	BugService.setPaused(player, false)
	if not ok then
		warn("[StoreService] Ad failed:", result)
	end
	return ok
end

-- Shows the Starter Pack once, right after the first sale.
function StoreService.onSale(player)
	local data = DataService.get(player)
	if data and not data.starterOffered and not data.starterBought and Products.StarterPack.id ~= 0 then
		data.starterOffered = true
		offerRemote:FireClient(player)
	end
end

function StoreService.view(player)
	local data = DataService.get(player)
	return {
		starterBought = data and data.starterBought or false,
		starterId = Products.StarterPack.id,
		meteorId = Products.MeteorShower.id,
		boosts = data and data.boosts or {},
		-- The Luck boost is only offered once Roblox confirms it is allowed here.
		luckAllowed = randomRestricted[player] == false,
	}
end

function StoreService.addPlayer(player)
	task.spawn(function()
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		randomRestricted[player] = not ok or info.ArePaidRandomItemsRestricted == true
		if player.Parent then
			onChanged(player)
		end
	end)
end

function StoreService.removePlayer(player)
	randomRestricted[player] = nil
end

function StoreService.start(deps, petService, bugService, starterOfferRemote, plotService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PetService = petService
	BugService = bugService
	PlotService = plotService
	offerRemote = starterOfferRemote
	MarketplaceService.ProcessReceipt = processReceipt
end

return StoreService
