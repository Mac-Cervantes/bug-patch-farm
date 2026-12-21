-- Robux purchases and rewarded ads.
-- Everything sold here has fixed contents (no random rolls) except the Luck
-- boost, which shows its odds first. Purchases always go through Roblox's own confirm prompt.

local MarketplaceService = game:GetService("MarketplaceService")
local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)

local StoreService = {}

local DataService, PetService, BugService, PlotService, onChanged, notify, announce
local partyUntil = 0 -- os.time() the Server Party runs out
StoreService.onParty = nil -- set by Main: function(buyer)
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
	PetService.grantPet(player, pack.pet, "Green Thumb") -- fixed Ability: nothing random in a purchase
	PetService.grantPower(player, pack.power)
	BugService.grantMeteors(player, pack.meteors)
	data.starterBought = true
	data.confetti = true -- the Confetti Blaster; switch to it in the Shop or at the defense store
	notify(player, "Starter Pack unlocked! Check your Pets menu to give your Bee its Laser Eyes.", Color3.fromRGB(255, 215, 0), true)
end

grants[Products.DefenderPack] = function(player, data)
	local pack = Products.DefenderPackContents
	PetService.grantPet(player, pack.pet, pack.ability)
	PetService.grantPower(player, pack.power)
	BugService.grantMeteors(player, pack.meteors)
	for _ = 1, pack.robotPasses do
		BugService.grantRobotPass(player) -- 15 minutes each
	end
	if StoreService.fence then
		StoreService.fence.raiseTo(player, pack.fenceTier)
	end
	data.defenderBought = true
	notify(player, "Defender Pack unlocked! Give your Puppy its Freeze Beam in the Pets menu.", Color3.fromRGB(255, 215, 0), true)
end

-- Garden skins and pet packs (looks only; see CosmeticsService).
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
for skinName, skin in Cosmetics.Skins do
	local product = skin.product and Products[skin.product] -- earned skins have no product
	if product then
		grants[product] = function(player)
			StoreService.cosmetics.grantSkin(player, skinName)
		end
	end
end
for key, pack in Products.PetPackContents do
	grants[Products[key]] = function(player, data)
		PetService.grantPet(player, pack.pet, pack.ability)
		for _, name in pack.wear do
			StoreService.cosmetics.grantWear(player, name, true)
		end
		data.packsOwned = data.packsOwned or {}
		data.packsOwned[key] = true
		notify(player, ("%s unlocked! Your pets are wearing their new outfit."):format(Products[key].name), Color3.fromRGB(255, 215, 0), true)
	end
end

grants[Products.SillyMeteors] = function(player, data)
	StoreService.cosmetics.grantMeteorLooks(player)
	data.packsOwned = data.packsOwned or {}
	data.packsOwned.SillyMeteors = true
	notify(player, "Silly Meteor Pack unlocked! Your meteors are now rubber ducks. Change them in the Shop.", Color3.fromRGB(255, 215, 0), true)
end

-- Server Party: 2x Coins for everyone on this server. Buying again adds time.
grants[Products.ServerParty] = function(player)
	partyUntil = math.max(partyUntil, os.time()) + Products.ServerParty.seconds
	announce(("🎉 %s started a SERVER PARTY! Everyone gets 2x Coins for %d minutes!"):format(player.DisplayName, Products.ServerParty.seconds // 60), Color3.fromRGB(255, 215, 0))
	for _, other in Players:GetPlayers() do
		onChanged(other)
	end
	if StoreService.onParty then
		task.spawn(StoreService.onParty, player)
	end
end

-- Coin bundles: a fixed amount of Coins.
for _, bundle in Products.Coins do
	grants[bundle] = function(player, data)
		data.coins += bundle.coins
		notify(player, ("+%d Coins!"):format(bundle.coins), Color3.fromRGB(255, 215, 0), true)
	end
end

grants[Products.Fireworks] = function(player)
	StoreService.fireworks.grant(player, Products.Fireworks.count)
end

grants[Products.SeasonPass] = function(player)
	StoreService.season.grantPremium(player)
end

grants[Products.ConfettiBlaster] = function(player)
	StoreService.blaster.grantConfetti(player)
end

-- Winter Pass Premium: fixed, listed rewards (see shared/Season.lua).
grants[Products.WinterPass] = function(player)
	StoreService.season.grantPremium(player)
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

-- Pick a Pet. The player chooses a pet, the server remembers the choice, and
-- the receipt for that rarity's product hands over exactly that pet. If the
-- choice is lost (for example the player rejoined mid-purchase) the purchase
-- is kept as a token for that rarity and used on their next pick, for free.
local Pets = require(ReplicatedStorage.Shared.Pets)
local pickRemote

local function givePick(player, data, petName)
	local info = Pets.ByName[petName]
	PetService.grantPet(player, petName, Products.PickAbility[info.role])
	data.pendingPick = nil
	notify(player, ("You got your %s!"):format(petName), Color3.fromRGB(255, 215, 0), true)
	if pickRemote then
		pickRemote:FireClient(player, petName)
	end
end

for rarity, product in Products.Picks do
	grants[product] = function(player, data)
		local wanted = data.pendingPick
		if wanted and PetService.canPick(wanted) and Pets.ByName[wanted].rarity == rarity then
			givePick(player, data, wanted)
		else
			data.pickTokens = data.pickTokens or {}
			data.pickTokens[rarity] = (data.pickTokens[rarity] or 0) + 1
			notify(player, ("Purchase saved! Pick any %s pet at Rancher Roy."):format(rarity), Color3.fromRGB(255, 215, 0), true)
		end
	end
end

-- Robux eggs: one ordinary hatch of that egg, same odds as the Coin price.
for eggName, product in Products.Eggs do
	grants[product] = function(player)
		local ok, result = PetService.hatch(player, eggName, true, true)
		if not ok then
			error("hatch failed: " .. tostring(result))
		end
		if pickRemote then
			pickRemote:FireClient(player, result, eggName)
		end
	end
end

-- The player tapped "Pick this pet". Returns "granted" if a saved purchase
-- paid for it, or the product id to show Roblox's purchase prompt for.
function StoreService.pickPet(player, petName)
	local data = DataService.get(player)
	if not data or not PetService.canPick(petName) then
		return nil
	end
	local rarity = Pets.ByName[petName].rarity
	local product = Products.Picks[rarity]
	if data.pickTokens and (data.pickTokens[rarity] or 0) > 0 then
		data.pickTokens[rarity] -= 1
		givePick(player, data, petName)
		onChanged(player)
		return "granted"
	end
	if not product or product.id == 0 then
		return nil
	end
	data.pendingPick = petName
	return product.id
end

-- Which boosts a player has running right now.
function StoreService.activeBoosts(player)
	local data = DataService.get(player)
	local boosts = data and data.boosts or {}
	local now = os.time()
	return {
		grow = (boosts.grow or 0) > now,
		coins = (boosts.coins or 0) > now or partyUntil > now, -- the Server Party counts for everyone
		luck = (boosts.luck or 0) > now,
	}
end

local function productFor(id)
	for _, product in Products do
		if typeof(product) == "table" and product.id and product.id ~= 0 and product.id == id then
			return product
		end
	end
	for _, product in Products.Picks do
		if product.id ~= 0 and product.id == id then
			return product
		end
	end
	for _, product in Products.Coins do
		if product.id ~= 0 and product.id == id then
			return product
		end
	end
	for _, product in Products.Eggs do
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
		boosts = data and data.boosts or {},
		-- The Luck boost is only offered once Roblox confirms it is allowed here.
		luckAllowed = randomRestricted[player] == false,
		pickTokens = data and data.pickTokens or {},
		partyUntil = partyUntil,
		fireworks = data and data.fireworks or 0,
		owned = {
			StarterPack = data and data.starterBought or false,
			DefenderPack = data and data.defenderBought or false,
			RoyalPupPack = data and data.packsOwned and data.packsOwned.RoyalPupPack or false,
			PartyBunnyPack = data and data.packsOwned and data.packsOwned.PartyBunnyPack or false,
			SillyMeteors = data and data.packsOwned and data.packsOwned.SillyMeteors or false,
		},
		cosmetics = StoreService.cosmetics and StoreService.cosmetics.view(player) or nil,
	}
end

-- Game passes (see Products.PassKeys). Gives a pass's contents once per
-- save: the pack's own "owned" flag stops it being handed out twice.
local function passOwnedFlag(data, key)
	if key == "StarterPack" then
		return data.starterBought == true
	elseif key == "DefenderPack" then
		return data.defenderBought == true
	end
	return data.packsOwned ~= nil and data.packsOwned[key] == true
end

local function grantPass(player, key)
	local data = DataService.get(player)
	local product = Products[key]
	if not data or not product or not grants[product] or passOwnedFlag(data, key) then
		return
	end
	local ok, err = pcall(grants[product], player, data)
	if not ok then
		warn("[StoreService] pass grant failed:", key, err)
		return
	end
	if not passOwnedFlag(data, key) then
		return -- the grant did not finish; try again next time they join
	end
	onChanged(player)
	task.spawn(DataService.save, player)
end

local function checkPasses(player)
	task.wait(3) -- let the garden and pets finish setting up first
	if not player.Parent then
		return
	end
	for _, key in Products.PassKeys do
		local product = Products[key]
		if product and product.pass and product.pass ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, product.pass)
			end)
			if ok and owns and player.Parent then
				grantPass(player, key)
			end
		end
	end
end

function StoreService.addPlayer(player)
	task.spawn(checkPasses, player)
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

function StoreService.setPickRemote(remote)
	pickRemote = remote
end

function StoreService.start(deps, petService, bugService, starterOfferRemote, plotService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	PetService = petService
	BugService = bugService
	PlotService = plotService
	offerRemote = starterOfferRemote
	MarketplaceService.ProcessReceipt = processReceipt
	-- Bought a pass inside the game: hand it over right away.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if not bought then
			return
		end
		for _, key in Products.PassKeys do
			if Products[key].pass == passId then
				grantPass(player, key)
			end
		end
	end)
end

return StoreService
