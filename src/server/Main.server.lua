-- Server entry point: builds the world, wires services together and owns the
-- remotes the client uses.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Seeds = require(ReplicatedStorage.Shared.Seeds)
local Products = require(ReplicatedStorage.Shared.Products)
local MarketplaceService = game:GetService("MarketplaceService")
local Services = script.Parent:WaitForChild("Services")
local World = require(Services.World)
local DataService = require(Services.DataService)
local ShopService = require(Services.ShopService)
local PlotService = require(Services.PlotService)
local PetService = require(Services.PetService)
local DailyService = require(Services.DailyService)
local WeatherService = require(Services.WeatherService)
local BugService = require(Services.BugService)
local BossService = require(Services.BossService)
local FenceService = require(Services.FenceService)
local JarService = require(Services.JarService)
local MerchantService = require(Services.MerchantService)
local WildsService = require(Services.WildsService)
local WildsQuests = require(Services.WildsQuests)
local LevelService = require(Services.LevelService)
local CosmeticsService = require(Services.CosmeticsService)
local SeasonService = require(Services.SeasonService)
local BlasterService = require(Services.BlasterService)
local GnomeService = require(Services.GnomeService)
local HolidayService = require(Services.HolidayService)
local DecorService = require(Services.DecorService)
local FireworksService = require(Services.FireworksService)
local ThanksService = require(Services.ThanksService)
local Mall = require(Services.Mall)
local RatingService = require(Services.RatingService)
local EmoteService = require(Services.EmoteService)
local SnackService = require(Services.SnackService)
local Bugs = require(ReplicatedStorage.Shared.Bugs)
local NightService = require(Services.NightService)
local StoreService = require(Services.StoreService)
local GuideService = require(Services.GuideService)
local FunnelService = require(Services.FunnelService)

-- Remotes ---------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local StateChanged = remote("RemoteEvent", "StateChanged") -- server -> client: full state
local Notify = remote("RemoteEvent", "Notify") -- server -> client: toast
local OpenShop = remote("RemoteEvent", "OpenShop") -- server -> client
local SelectSeed = remote("RemoteEvent", "SelectSeed") -- client -> server
local GoHome = remote("RemoteEvent", "GoHome") -- client -> server
local BuySeed = remote("RemoteFunction", "BuySeed") -- client -> server
local OpenPetShop = remote("RemoteEvent", "OpenPetShop") -- server -> client
local OpenGym = remote("RemoteEvent", "OpenGym") -- server -> client
local OpenSnacks = remote("RemoteEvent", "OpenSnacks") -- server -> client: Chef Crumb's cart
local BuySnack = remote("RemoteEvent", "BuySnack") -- client -> server: snack name
local ShowEmoji = remote("RemoteEvent", "ShowEmoji") -- client -> server: emoji number
local RatePrompt = remote("RemoteEvent", "RatePrompt") -- server -> client: show the "tap 👍" popup
local ThanksOffer = remote("RemoteEvent", "ThanksOffer") -- server -> client: offer id, helper name, helper user id, what they did
local SendThanks = remote("RemoteEvent", "SendThanks") -- client -> server: offer id
local LaunchFireworks = remote("RemoteEvent", "LaunchFireworks") -- client -> server
local OpenBoutique = remote("RemoteEvent", "OpenBoutique") -- server -> client: the Boutique opens the Shop window
local OpenDecor = remote("RemoteEvent", "OpenDecor") -- server -> client: Designer Dash's store
local DecorBuy = remote("RemoteEvent", "DecorBuy") -- client -> server: piece name (buy, fix, show or put away)
local OpenDefense = remote("RemoteEvent", "OpenDefense") -- server -> client: Agent Thorn's store
local DefenseBuy = remote("RemoteEvent", "DefenseBuy") -- client -> server: "fence" or "robot"
local TrainPet = remote("RemoteFunction", "TrainPet") -- client -> server: pet id
local OpenEgg = remote("RemoteEvent", "OpenEgg") -- server -> client: egg name
local HatchEgg = remote("RemoteFunction", "HatchEgg") -- client -> server
local PickPet = remote("RemoteFunction", "PickPet") -- client -> server: pet name; returns "granted" or a product id
local SetSkin = remote("RemoteEvent", "SetSkin") -- client -> server: skin name (tap again to take it off)
local ToggleWear = remote("RemoteEvent", "ToggleWear") -- client -> server: outfit piece name
local BuyGnome = remote("RemoteEvent", "BuyGnome") -- client -> server: one Gnome Crate for Coins
local UpgradeBlaster = remote("RemoteEvent", "UpgradeBlaster") -- client -> server
local SelectWeapon = remote("RemoteEvent", "SelectWeapon") -- client -> server: "none", "water", "confetti", "snow", or "throw" (a snowball for fun)
local ChooseGarden = remote("RemoteEvent", "ChooseGarden") -- server -> client: friends to start beside, seconds to choose
local GardenChosen = remote("RemoteEvent", "GardenChosen") -- client -> server: friend's user id, or 0 for anywhere
local PetPicked = remote("RemoteEvent", "PetPicked") -- server -> client: pet name, to play the reveal
local EquipPet = remote("RemoteEvent", "EquipPet") -- client -> server: pet id
local ReleasePet = remote("RemoteEvent", "ReleasePet") -- client -> server: pet id
local SetPower = remote("RemoteEvent", "SetPower") -- client -> server: pet id, power name or nil
local ClaimDaily = remote("RemoteFunction", "ClaimDaily") -- client -> server
local ClaimQuest = remote("RemoteFunction", "ClaimQuest") -- client -> server: quest index
local UseMeteor = remote("RemoteFunction", "UseMeteor") -- client -> server
local WatchAd = remote("RemoteFunction", "WatchAd") -- client -> server
local OfferStarter = remote("RemoteEvent", "OfferStarter") -- server -> client
remotes.Parent = ReplicatedStorage

-- Fair play ---------------------------------------------------------------
-- Every remote is rate limited per player, so a script that spams one
-- cannot flood the server. Everything a remote asks for is still checked by
-- the service that handles it (ownership, Coins, stock).
local lastCall = {} -- [Player] = { [remote name] = os.clock() }
local function tooFast(player, name)
	local calls = lastCall[player]
	if not calls then
		calls = {}
		lastCall[player] = calls
	end
	local now = os.clock()
	if calls[name] and now - calls[name] < 0.12 then
		return true
	end
	calls[name] = now
	return false
end

-- Players pass through each other, so nobody can block a vendor, a garden
-- or a dig spot by standing in the way (or push anyone around).
local PhysicsService = game:GetService("PhysicsService")
PhysicsService:RegisterCollisionGroup("Players")
PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
local function ghost(character)
	local function set(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Players"
		end
	end
	for _, part in character:GetDescendants() do
		set(part)
	end
	character.DescendantAdded:Connect(set)
end

-- State sync ------------------------------------------------------------
local function snapshot(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	local backpackValue = 0
	for _, crop in data.backpack do
		backpackValue += crop.value
	end
	local collected = 0
	for _ in data.collection do
		collected += 1
	end
	return {
		coins = data.coins,
		seeds = data.seeds,
		selected = PlotService.ensureSeed(player, data),
		backpackCount = #data.backpack,
		backpackMax = PlotService.backpackSize(player),
		backpackValue = backpackValue,
		collected = collected,
		shop = ShopService.getView(player),
		pets = PetService.view(player),
		daily = DailyService.view(player),
		weather = WeatherService.view(),
		swarm = BugService.view(player),
		boss = BossService.view(),
		level = LevelService.view(player),
		store = StoreService.view(player),
		season = SeasonService.view(player),
		blaster = BlasterService.view(player),
		gnomes = GnomeService.view(player),
		holiday = HolidayService.view(),
		fence = FenceService.view(player),
		decor = DecorService.view(player),
		emotes = EmoteService.unlocked(player),
		snack = SnackService.view(player),
		guide = GuideService.get(player),
		now = os.time(), -- lets the client correct for a wrong phone clock
		swarmWeekend = GameConfig.isSwarmWeekend(os.time()),
	}
end

local pendingSync = {}
local function onChanged(player)
	-- Batch several changes in one frame into one network message.
	if pendingSync[player] then
		return
	end
	pendingSync[player] = true
	task.defer(function()
		pendingSync[player] = nil
		if player.Parent then
			local state = snapshot(player)
			if state then
				StateChanged:FireClient(player, state)
				local leaderstats = player:FindFirstChild("leaderstats")
				if leaderstats then
					leaderstats.Coins.Value = state.coins
				end
			end
		end
	end)
end

local function notify(player, text, color, big)
	Notify:FireClient(player, text, color, big)
end

local function announce(text, color)
	Notify:FireAllClients(text, color, true)
end

local deps = {
	DataService = DataService,
	onChanged = onChanged,
	notify = notify,
	announce = announce,
	track = function(player, kind, amount)
		DailyService.track(player, kind, amount)
		LevelService.track(player, kind, amount)
		SeasonService.track(player, kind, amount)
		if kind == "sell" then
			StoreService.onSale(player)
		end
	end,
}

-- Boot ------------------------------------------------------------------
local world = World.build()
DataService.start()
ShopService.start(deps)
PlotService.start(deps, world.plotsFolder)
PetService.start(deps)
DailyService.start(deps, PetService)
WeatherService.start(deps, function()
	for _, player in Players:GetPlayers() do
		onChanged(player)
	end
end)
BugService.start(deps, PlotService, PetService)
BossService.start(deps, PetService, BugService)
BlasterService.start(deps, BugService, BossService)
UpgradeBlaster.OnServerEvent:Connect(function(player, which)
	if tooFast(player, "UpgradeBlaster") then
		return
	end
	if which == "confetti" then
		BlasterService.confetti(player)
	else
		BlasterService.upgrade(player)
	end
end)
SelectWeapon.OnServerEvent:Connect(function(player, which, targetId)
	if tooFast(player, "SelectWeapon") or typeof(which) ~= "string" then
		return
	end
	if which == "throw" then
		BlasterService.throwForFun(player, targetId)
	else
		BlasterService.select(player, which)
	end
end)
BugService.bossMeteor = BossService.meteor
FenceService.start(deps, PlotService)
BugService.fence = FenceService
StoreService.fence = FenceService
JarService.start(deps, PlotService)
GnomeService.start(deps, PlotService, BugService)
HolidayService.start(deps, PetService)
DecorService.start(deps, PlotService, BugService)
BugService.holidayTheme = function()
	local holiday = HolidayService.current()
	return holiday and holiday.theme and Bugs.HolidayThemes[holiday.theme] or nil
end
BugService.onDefeat = function(player, themeName, ...)
	if not Bugs.HolidayThemes[themeName] then -- holiday attackers have no trophy jars
		JarService.onDefeat(player, themeName, ...)
	end
	GnomeService.onDefeat(player)
end
BuyGnome.OnServerEvent:Connect(function(player)
	if tooFast(player, "BuyGnome") then
		return
	end
	GnomeService.buyCrate(player)
end)
MerchantService.start(deps)
WildsService.start(deps, PetService)
LevelService.start(deps, PetService)
CosmeticsService.start(deps, PlotService, PetService)
StoreService.cosmetics = CosmeticsService
BugService.meteorLook = CosmeticsService.meteorLook
WildsQuests.start(deps, { WildsService = WildsService, PetService = PetService, CosmeticsService = CosmeticsService, GnomeService = GnomeService, World = World, Mall = Mall, PlotService = PlotService, NightService = NightService })
BugService.onMeteor = WildsQuests.meteorLanded
SeasonService.start(deps, PetService, BugService, CosmeticsService)
StoreService.season = SeasonService
StoreService.blaster = BlasterService
SnackService.start(deps)
world.foodPrompt.Triggered:Connect(function(player)
	OpenSnacks:FireClient(player)
end)
BuySnack.OnServerEvent:Connect(function(player, name)
	if tooFast(player, "BuySnack") then
		return
	end
	SnackService.buy(player, name)
end)
EmoteService.start(deps)
ShowEmoji.OnServerEvent:Connect(function(player, index)
	EmoteService.show(player, index)
end)
ThanksService.start(deps, ThanksOffer)
RatingService.start(deps, RatePrompt, function(player)
	return BugService.view(player).active
end)
BugService.onWin = RatingService.moment
PetService.onHatch = RatingService.hatched
BugService.onHelp = ThanksService.offer
BossService.onHelp = ThanksService.offer
WildsService.onHelp = ThanksService.offer
StoreService.onParty = function(buyer)
	for _, other in Players:GetPlayers() do
		ThanksService.offer(other, buyer, "started a Server Party")
	end
end
SendThanks.OnServerEvent:Connect(function(player, id)
	if tooFast(player, "SendThanks") then
		return
	end
	ThanksService.send(player, id)
end)
FireworksService.start(deps)
StoreService.fireworks = FireworksService
LaunchFireworks.OnServerEvent:Connect(function(player)
	FireworksService.launch(player)
end)
NightService.start(deps)
PlotService.isNight = NightService.isNight
BugService.isNight = NightService.isNight
LevelService.onLevelChanged = function(player, level)
	PlotService.refreshBadge(player)
	if level >= 5 then
		CosmeticsService.grantWear(player, "Flower Crown") -- free outfit piece
	end
end
BossService.onWin = function(player)
	CosmeticsService.grantWear(player, "Viking Helmet") -- free outfit piece
end
SetSkin.OnServerEvent:Connect(function(player, name)
	if tooFast(player, "SetSkin") then
		return
	end
	CosmeticsService.setSkin(player, name)
end)
ToggleWear.OnServerEvent:Connect(function(player, name)
	if tooFast(player, "ToggleWear") then
		return
	end
	if typeof(name) == "string" and name:sub(1, 7) == "meteor:" then
		CosmeticsService.setMeteorLook(player, name:sub(8))
		return
	end
	CosmeticsService.toggleWear(player, name)
end)
StoreService.start(deps, PetService, BugService, OfferStarter, PlotService)
GuideService.start(deps, PlotService, BugService)
FunnelService.start(deps, BugService, GameConfig)
local winterOn = require(Services.WinterService).start() -- December only
-- Trees, fences, paths, lamps, hills and lighting. Never let scenery stop the game from starting.
task.spawn(function()
	local ok, err = pcall(function()
		local Scenery = require(Services.Scenery)
		Scenery.build(winterOn == true)
		WildsService.keepClearOf(Scenery.solids)
	end)
	if not ok then
		warn("[Scenery] failed:", err)
	end
end)
-- Pet boosts, with any paid boosts the player has running stacked on top.
PlotService.getBoosts = function(player)
	local boosts = PetService.getBoosts(player)
	local paid = StoreService.activeBoosts(player)
	if paid.grow then
		boosts.growSpeed = (1 + boosts.growSpeed) * 2 - 1
	end
	if paid.coins then
		boosts.sell = (1 + (boosts.sell or 0)) * 2 - 1
	end
	if paid.luck then
		boosts.luck.All = (boosts.luck.All or 1) * 2
	end
	return boosts
end
PlotService.weatherBoost = WeatherService.mutationBoost

UseMeteor.OnServerInvoke = function(player)
	if tooFast(player, "UseMeteor") then
		return false, "Slow down."
	end
	return BugService.useMeteor(player)
end
local watchingAd = {}
WatchAd.OnServerInvoke = function(player)
	if tooFast(player, "WatchAd") then
		return false, "Slow down."
	end
	if watchingAd[player] then
		return false
	end
	watchingAd[player] = true
	local ok = StoreService.watchAd(player)
	watchingAd[player] = nil
	return ok
end
ClaimDaily.OnServerInvoke = function(player)
	if tooFast(player, "ClaimDaily") then
		return false, "Slow down."
	end
	return DailyService.claimLogin(player)
end
ClaimQuest.OnServerInvoke = function(player, index)
	if tooFast(player, "ClaimQuest") then
		return false, "Slow down."
	end
	return DailyService.claimQuest(player, index)
end


local lastHatch = {}
HatchEgg.OnServerInvoke = function(player, eggName)
	if tooFast(player, "HatchEgg") then
		return false, "Slow down."
	end
	if lastHatch[player] and os.clock() - lastHatch[player] < 0.5 then
		return false, "Slow down!"
	end
	lastHatch[player] = os.clock()
	return PetService.hatch(player, eggName)
end
StoreService.setPickRemote(PetPicked)
PickPet.OnServerInvoke = function(player, petName)
	if tooFast(player, "PickPet") then
		return false, "Slow down."
	end
	return StoreService.pickPet(player, petName)
end
EquipPet.OnServerEvent:Connect(function(player, petId)
	if tooFast(player, "EquipPet") then
		return
	end
	PetService.toggleEquip(player, petId)
end)
ReleasePet.OnServerEvent:Connect(function(player, petId)
	if tooFast(player, "ReleasePet") then
		return
	end
	PetService.release(player, petId)
end)
SetPower.OnServerEvent:Connect(function(player, petId, powerName)
	if tooFast(player, "SetPower") then
		return
	end
	PetService.setPower(player, petId, powerName)
end)

-- Rancher Roy opens the pet shop menu (every egg and capsule).
world.petPrompt.Triggered:Connect(function(player)
	OpenPetShop:FireClient(player)
end)

world.boutiquePrompt.Triggered:Connect(function(player)
	OpenBoutique:FireClient(player)
end)
world.decorPrompt.Triggered:Connect(function(player)
	OpenDecor:FireClient(player)
end)
DecorBuy.OnServerEvent:Connect(function(player, name, action)
	if tooFast(player, "DecorBuy") then
		return
	end
	DecorService.buy(player, name, action)
end)
world.defensePrompt.Triggered:Connect(function(player)
	OpenDefense:FireClient(player)
end)
DefenseBuy.OnServerEvent:Connect(function(player, what)
	if tooFast(player, "DefenseBuy") then
		return
	end
	if what == "fence" then
		FenceService.upgrade(player)
	elseif what == "robot" then
		BugService.hireRobot(player)
	end
end)
world.gymPrompt.Triggered:Connect(function(player)
	OpenGym:FireClient(player)
end)

local lastTrain = {}
TrainPet.OnServerInvoke = function(player, petId)
	if tooFast(player, "TrainPet") then
		return false, "Slow down."
	end
	if lastTrain[player] and os.clock() - lastTrain[player] < 0.5 then
		return false, "Slow down!"
	end
	lastTrain[player] = os.clock()
	return PetService.train(player, petId)
end

-- Walking up to a mall window and tapping Buy buys the item on show, with
-- the same checks as the vendor. Eggs open their own screen (odds are shown
-- there); Robux items use Roblox's own purchase prompt.
Mall.onBuy = function(player, shop, entry, deal)
	local data = DataService.get(player)
	if tooFast(player, "MallWindow") or not data or typeof(entry) ~= "table" then
		return
	end
	local red, green = Color3.fromRGB(255, 120, 120), Color3.fromRGB(150, 255, 170)
	-- A deal takes Coins off the price: they are lent before the shop's own
	-- checks run and taken back if nothing was bought.
	local function withDeal(buy)
		local off = deal and deal.off or 0
		local before = data.coins
		data.coins += off
		buy()
		if data.coins >= before + off then
			data.coins -= off -- nothing was bought
			onChanged(player)
			return false
		end
		if deal then
			local left = deal.used()
			notify(player, left > 0 and ("Deal! You saved %d Coins. %d more at this price."):format(off, left) or ("Deal! You saved %d Coins. Now it is back to the normal price."):format(off), green)
		end
		onChanged(player)
		return true
	end
	if shop == "seeds" then
		local message
		local ok = withDeal(function()
			local _
			_, message = ShopService.buy(player, entry.id)
		end)
		if not ok then
			notify(player, message or "Could not buy that.", red)
		elseif not deal then
			notify(player, ("+1 %s"):format(entry.name), green)
		end
	elseif shop == "pets" then
		OpenEgg:FireClient(player, entry.id)
	elseif shop == "boutique" then
		local product = Products[entry.id]
		if not product or product.id == 0 then
			OpenBoutique:FireClient(player)
		elseif entry.skin and CosmeticsService.ownsSkin(player, entry.skin) then
			notify(player, "You already own this skin. Put it on in the Shop.", green)
		elseif entry.pack and StoreService.view(player).owned[entry.id] then
			notify(player, "You already own this pack.", green)
		else
			Products.prompt(MarketplaceService, player, product)
		end
	elseif shop == "decor" then
		withDeal(function()
			DecorService.buy(player, entry.id, "buy")
		end)
	elseif shop == "snacks" then
		withDeal(function()
			SnackService.buy(player, entry.id)
		end)
	elseif shop == "defense" then
		OpenDefense:FireClient(player)
	elseif shop == "gym" then
		OpenGym:FireClient(player)
	elseif shop == "market" then
		PlotService.sellAll(player)
	end
end
world.shopPrompt.Triggered:Connect(function(player)
	OpenShop:FireClient(player)
	onChanged(player)
end)
world.marketPrompt.Triggered:Connect(function(player)
	PlotService.sellAll(player)
end)

BuySeed.OnServerInvoke = function(player, seedName)
	if tooFast(player, "BuySeed") then
		return false, "Slow down."
	end
	return ShopService.buy(player, seedName)
end

SelectSeed.OnServerEvent:Connect(function(player, seedName)
	if tooFast(player, "SelectSeed") then
		return
	end
	if seedName ~= nil and (typeof(seedName) ~= "string" or not Seeds.get(seedName)) then
		return
	end
	player:SetAttribute("SelectedSeed", seedName)
	onChanged(player)
end)

local lastHome = {}
GoHome.OnServerEvent:Connect(function(player)
	if tooFast(player, "GoHome") then
		return
	end
	if lastHome[player] and os.clock() - lastHome[player] < 2 then
		return
	end
	lastHome[player] = os.clock()
	PlotService.teleportHome(player)
end)

-- Players ---------------------------------------------------------------
local function onPlayerAdded(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats
	leaderstats.Parent = player

	player:SetAttribute("Opening", true) -- hides the extra menus until the save says otherwise
	-- Before anything is loaded: with a friend on the server, the player picks
	-- whose garden to start beside (a face button each). No tap means the
	-- first friend.
	local wanted
	local options = PlotService.startOptions(player)
	if not player.Parent then
		return
	end
	if #options > 0 then
		wanted = options[1].plot
		local done = false
		local connection
		connection = GardenChosen.OnServerEvent:Connect(function(who, userId)
			if who ~= player or done then
				return
			end
			done = true
			wanted = nil -- "Anywhere"
			for _, option in options do
				if option.userId == userId then
					wanted = option.plot
				end
			end
		end)
		ChooseGarden:FireClient(player, options, 15)
		local waited = 0
		while not done and waited < 30 and player.Parent do -- allows for a slow phone still loading
			waited += task.wait(0.2)
		end
		done = true
		connection:Disconnect()
		if not player.Parent then
			return
		end
	end
	DataService.load(player)
	if not player.Parent then
		DataService.release(player)
		return
	end
	if DataService.get(player).tutorialDone then
		player:SetAttribute("Opening", nil)
	end
	ShopService.addPlayer(player)
	PetService.addPlayer(player)
	StoreService.addPlayer(player)
	DailyService.addPlayer(player)
	local plot = PlotService.assign(player, wanted)
	if not plot then
		player:Kick("This server is full. Please join another one!")
		return
	end
	FenceService.addPlayer(player)
	BlasterService.addPlayer(player)
	GnomeService.refresh(player)
	HolidayService.addPlayer(player)
	SnackService.addPlayer(player)
	RatingService.addPlayer(player)
	DecorService.refresh(player)
	JarService.addPlayer(player)
	WildsQuests.addPlayer(player)
	CosmeticsService.applySkin(player)
	PetService.refreshFollowers(player) -- now that outfits can be read

	local data = DataService.get(player)
	for _, name in Seeds.Order do
		if data.seeds[name] then
			player:SetAttribute("SelectedSeed", name)
			break
		end
	end

	player.CharacterAdded:Connect(ghost)
	if player.Character then
		ghost(player.Character)
	end
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		PlotService.teleportHome(player)
	end)
	if player.Character then
		PlotService.teleportHome(player)
	end

	onChanged(player)
	task.spawn(BugService.startTutorial, player)
	FunnelService.addPlayer(player)
	local warning = player:GetAttribute("DataWarning")
	if warning then
		notify(player, warning, Color3.fromRGB(255, 120, 120))
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	GnomeService.removePlayer(player)
	DecorService.removePlayer(player)
	FireworksService.removePlayer(player)
	ThanksService.removePlayer(player)
	RatingService.removePlayer(player)
	Mall.removePlayer(player)
	EmoteService.removePlayer(player)
	SnackService.removePlayer(player)
	BlasterService.removePlayer(player)
	CosmeticsService.removePlayer(player) -- before the garden is released, to put its plain look back
	PlotService.release(player)
	ShopService.removePlayer(player)
	PetService.removePlayer(player)
	StoreService.removePlayer(player)
	BugService.removePlayer(player)
	WildsQuests.removePlayer(player)
	WildsService.removePlayer(player)
	JarService.removePlayer(player)
	BossService.removePlayer(player)
	watchingAd[player] = nil
	lastHatch[player] = nil
	lastTrain[player] = nil
	DataService.release(player)
	lastHome[player] = nil
	lastCall[player] = nil
end)
