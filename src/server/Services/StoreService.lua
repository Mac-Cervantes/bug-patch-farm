-- Robux purchases and rewarded ads.
-- Everything sold here has fixed contents (no random rolls), so no odds
-- screen is needed. Purchases always go through Roblox's own confirm prompt.

local MarketplaceService = game:GetService("MarketplaceService")
local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)

local StoreService = {}

local DataService, PetService, BugService, onChanged, notify
local offerRemote

local grants = {}

grants[Products.MeteorShower] = function(player)
	BugService.grantMeteors(player, 1)
	notify(player, "You got a Meteor Shower!", Color3.fromRGB(255, 160, 60))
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

local function productFor(id)
	for _, product in { Products.MeteorShower, Products.StarterPack } do
		if product.id ~= 0 and product.id == id then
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
	}
end

function StoreService.start(deps, petService, bugService, starterOfferRemote)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PetService = petService
	BugService = bugService
	offerRemote = starterOfferRemote
	MarketplaceService.ProcessReceipt = processReceipt
end

return StoreService
