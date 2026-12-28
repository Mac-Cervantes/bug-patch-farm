local loaded = {}
local function ref(kind, name, folder) return { _mod = true, kind = kind, name = name, folder = folder } end
local sharedFolder = setmetatable({ _folder = "shared" }, { __index = function(t, k) if k == "WaitForChild" then return function(_, n) return t[n] end end if SOURCES.shared[k] then return ref("shared", k, t) end error("no shared module " .. tostring(k), 2) end })
local servicesFolder
servicesFolder = setmetatable({ _folder = "services" }, { __index = function(t, k) if k == "WaitForChild" then return function(_, n) return t[n] end end if SOURCES.services[k] then return ref("services", k, t) end error("no service module " .. tostring(k), 2) end })
local RS = game:GetService("ReplicatedStorage")
RS.Shared = sharedFolder
require = function(x)
	assert(type(x) == "table" and x._mod, "require of something that is not a module")
	local key = x.kind .. "/" .. x.name
	if loaded[key] == nil then
		local fn, err = loadstring(SOURCES[x.kind][x.name], x.name)
		if not fn then error("compile " .. x.name .. ": " .. tostring(err)) end
		local before = script
		script = { Parent = x.folder, Name = x.name }
		local ok, result = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
		script = before
		if not ok then error("LOAD " .. x.name .. ": " .. tostring(result), 0) end
		loaded[key] = result
	end
	return loaded[key]
end
MAIN = coroutine.running()
script = { Parent = { WaitForChild = function(_, n) assert(n == "Services") return servicesFolder end, Services = servicesFolder }, Name = "Main" }
local fn, err = loadstring(MAINSRC, "Main")
assert(fn, err)
local ok, result = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
print(ok and "MAIN STARTED OK" or ("MAIN FAILED: " .. tostring(result)))
if not ok then return end

-- A player joins.
local function makePlayer(id, name)
	local p = Instance.new("Player")
	p.Name = name p.DisplayName = name p.UserId = id
	p.Parent = game:GetService("Players")
	local ch = PLAYERS:CreateHumanoidModelFromDescription()
	ch.Name = name
	p.Character = ch
	table.insert(PLAYERLIST, p)
	return p
end
local p1 = makePlayer(101, "Tester")
local co = coroutine.create(function() PLAYERS.PlayerAdded:Fire(p1) end)
local ok2, err2 = coroutine.resume(co)
print(ok2 and ("JOIN ran, status " .. coroutine.status(co)) or ("JOIN FAILED: " .. tostring(err2) .. "\n" .. debug.traceback(co)))
do -- the opening: plant, quick first harvest, then the bugs, then the menus
	local Plot = require(servicesFolder.PlotService)
	local Bug = require(servicesFolder.BugService)
	local Guide = require(servicesFolder.GuideService)
	local data = require(servicesFolder.DataService).get(p1)
	local realOs, shift = os, 0
	os = setmetatable({ clock = function() return realOs.clock() + shift end, time = function(t) if t then return realOs.time(t) end return realOs.time() + shift end }, { __index = realOs })
	local function step(seconds)
		shift += seconds
		local w = WAITERS WAITERS = {}
		for _, item in w do RESUME(item.co) end
	end
	local plot = Plot.getPlot(p1)
	local entry = plot.tiles[1]
	local function tap() for _, h in entry.prompt.Triggered.handlers do h(p1) end end
	local hiddenAtStart = p1:GetAttribute("Opening")
	print("opening guide 1:", Guide.get(p1).text)
	tap()
	print("opening guide 2:", Guide.get(p1).text)
	step(2) step(4)
	print("opening guide 3:", Guide.get(p1).text, "| crop", table.concat(data.tiles["1"].mutations, " "))
	local early = Bug.view(p1).active
	tap()
	print("opening harvest: crops", data.stats.harvested, "worth", data.backpack[1].value)
	step(1) step(3)
	local during = Bug.view(p1)
	local base, far = plot.model.Base.Position, 0
	for _, x in workspace.Bugs:GetChildren() do if x:FindFirstChild("Face") then far = math.max(far, (x.Position - base).Magnitude) end end
	print("opening bugs: before harvest", early, "after", during.active, "tutorial", during.tutorial, "bugs", during.bugs, "furthest from garden", math.floor(far))
	Bug.useMeteor(p1)
	local q = QUEUE QUEUE = {}
	for _, item in q do item.fn(table.unpack(item.args)) end
	print("opening menus: hidden", hiddenAtStart, "then", p1:GetAttribute("Opening"), "| done", data.tutorialDone, "coins", data.coins, "(want hidden true then nil, done true, coins 200)")
	-- A player who does nothing still gets the bugs within about half a minute.
	local p2 = makePlayer(102, "Idler")
	task.spawn(function() PLAYERS.PlayerAdded:Fire(p2) end)
	local waited = 0
	while not Bug.view(p2).active and waited < 90 do step(1) waited += 1 end
	print("opening idle player: bugs after", waited, "seconds (want about 31)")
	for _, h in PLAYERS.PlayerRemoving.handlers do h(p2) end
	table.remove(PLAYERLIST, table.find(PLAYERLIST, p2))
	p2:Destroy()
	os = realOs
end
-- Run queued delays, waiting threads and heartbeats.
for round = 1, (ROUNDS or 60) do
	local w = WAITERS WAITERS = {}
	for _, item in w do if item.t <= 30 or round % 10 == 0 then RESUME(item.co) else table.insert(WAITERS, item) end end
	local q = QUEUE QUEUE = {}
	for _, item in q do 
		local okd, errd = xpcall(function() item.fn(table.unpack(item.args)) end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
		if not okd then print("DELAY ERROR", errd) end
	end
end
for i = 1, (BEATS or 40) do
	for _, h in HEARTBEAT.handlers do
		local okh, errh = xpcall(function() h(0.5) end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
		if not okh then print("HEARTBEAT ERROR", errh) break end
	end
end
print("fired", FIRED, "remotes", COUNT.RemoteEvent, "prompts", COUNT.ProximityPrompt)
do -- the new-player funnel: steps arrive once each, in order
	local Funnel = require(servicesFolder.FunnelService)
	local data = require(servicesFolder.DataService).get(p1)
	Funnel.check(p1)
	local inOrder = true
	for i, line in FUNNEL do if tonumber(line:match("^%d+")) ~= i then inOrder = false end end
	local before = #FUNNEL
	Funnel.check(p1)
	print("funnel steps sent:", #FUNNEL, "in order", inOrder, "repeat sends", #FUNNEL - before, "saved step", data.funnel, "| last:", FUNNEL[#FUNNEL], "(want in order true, repeat 0) | all:", FUNNELALL)
	local old = { tutorialDone = true, stats = { harvested = 5, earned = 0 }, tiles = {} }
	local realGet = require(servicesFolder.DataService).get
	require(servicesFolder.DataService).get = function() return old end
	local n = #FUNNEL
	Funnel.check(p1)
	require(servicesFolder.DataService).get = realGet
	print("funnel old player: sent", #FUNNEL - n, "saved step", old.funnel, "(want 0 and 99)")
end
do -- the rating popup: blocked in the first 5 minutes and during a swarm, then once a day
	local Rating = require(servicesFolder.RatingService)
	local Data = require(servicesFolder.DataService)
	local function settle() for i = 1, 2 do local q = QUEUE QUEUE = {} for _, item in q do item.fn(table.unpack(item.args)) end end end
	local function sent(fn) local before = FIRED fn() settle() return FIRED - before end
	local swarm = true
	Rating.start({ DataService = Data }, RS.Remotes.RatePrompt, function() return swarm end)
	swarm = false
	local early = sent(function() Rating.moment(p1) end)
	local realOs = os
	os = setmetatable({ clock = function() return realOs.clock() + 400 end }, { __index = realOs })
	swarm = true
	local during = sent(function() Rating.moment(p1) end)
	swarm = false
	local common = sent(function() Rating.hatched(p1, "Common") end)
	local first = sent(function() Rating.hatched(p1, "Epic") end)
	local again = sent(function() Rating.moment(p1) end)
	os = realOs
	print("rating popups: early", early, "during swarm", during, "common hatch", common, "epic hatch", first, "same day again", again, "(want 0 0 0 1 0)")
end
do -- boss fight: jump ahead in time so the boss arrives, then let it stomp
	local Boss = require(servicesFolder.BossService)
	local realOs = os
	local shift = 0
	os = setmetatable({ clock = function() return realOs.clock() + shift end, time = function(t) if t then return realOs.time(t) end return realOs.time() + shift end }, { __index = realOs })
	local seen = false
	p1.Character.HumanoidRootPart.CFrame = CFrame.new(10, 3, 62) -- beside the boss at the plaza front
	for step = 1, 40 do
		shift += (seen and 6 or 30)
		local w = WAITERS WAITERS = {}
		for _, item in w do RESUME(item.co) end
		local q = QUEUE QUEUE = {}
		for _, item in q do item.fn(table.unpack(item.args)) end
		for _, h in HEARTBEAT.handlers do h(0.6) end
		local q2 = QUEUE QUEUE = {}
		for _, item in q2 do item.fn(table.unpack(item.args)) end
		seen = seen or Boss.view().active
	end
	-- Two days on (not a boss day): only the Boogie Man visits. Watch him dance.
	shift += 2 * 86400
	local boogie, fever, moved, name = false, false, {}, nil
	for step = 1, 200 do
		shift += (boogie and 2 or 30)
		local w = WAITERS WAITERS = {}
		for _, item in w do RESUME(item.co) end
		local q = QUEUE QUEUE = {}
		for _, item in q do item.fn(table.unpack(item.args)) end
		for _, h in HEARTBEAT.handlers do h(0.3) end
		local q2 = QUEUE QUEUE = {}
		for _, item in q2 do item.fn(table.unpack(item.args)) end
		if Boss.view().active then
			boogie = true name = Boss.view().name
			fever = fever or workspace:GetAttribute("DanceFever") == true
			for _, x in workspace.Boss:GetChildren() do if x.Name == "Boss" then moved[math.floor(x.Position.X)] = true end end
		end
	end
	local spots = 0 for _ in moved do spots += 1 end
	os = realOs
	print("boss day", Boss.view().day, "boss appeared", seen, "stomp damage dealt", DAMAGED)
	print("weekday boss:", name, "| dance fever on", fever, "| off after", workspace:GetAttribute("DanceFever"), "| side-step spots", spots, "| still active", Boss.view().active)
end
do
	local n = 0
	for _, x in workspace:GetDescendants() do if x.Name == "Showpiece" then n += 1 end end
	print("showpieces on counters", n, "(want 42)")
end
do
	local n = 0
	for _, x in workspace:GetDescendants() do if x.Name == "DisplayModel" then n += 1 end end
	print("display models in cases", n, "(want 8)")
	-- every item of every case must build as a real model
	local MallMod = require(servicesFolder.Mall)
	if MallMod.selfTest then print("case items built / total:", MallMod.selfTest()) end
end
do -- mall windows: buy what each one shows, for every item in its rotation
	local MallMod = require(servicesFolder.Mall)
	local n, tries = 0, 0
	for _, x in workspace:GetDescendants() do
		if x.Name == "DisplayGlass" then
			local pr = x:FindFirstChildOfClass("ProximityPrompt")
			if pr then n += 1 for _, h in pr.Triggered.handlers do h(p1) tries += 1 end end
		end
	end
	local realOs = os
	local shift = 0
	os = setmetatable({ clock = function() return realOs.clock() + shift end }, { __index = realOs })
	local kinds = {}
	local realOnBuy = MallMod.onBuy
	for _, shop in { "seeds", "pets", "boutique", "decor", "snacks", "defense", "gym", "market" } do
		for _, entry in { { id = "Carrot", name = "Carrot seeds" }, { id = "StarterPack", pack = true }, { id = "CandySkin", skin = "Candy" }, { id = "Bench" }, { id = "Ice Cream" }, { id = "nope" }, {} } do
			shift += 1
			realOnBuy(p1, shop, entry)
		end
	end
	os = realOs
	-- deals: 3 seed buys at a case with 1000 Coins; the first two get the discount
	local Data = require(servicesFolder.DataService)
	local Seeds = require(sharedFolder.Seeds)
	local data = Data.get(p1)
	local cost = Seeds.get("Carrot") and Seeds.get("Carrot").cost or 0
	local used = 0
	local deal = { off = 3, used = function() used += 1 return 2 - used end }
	data.coins = 1000
	local os2 = os
	os = setmetatable({ clock = function() return os2.clock() + 900 end }, { __index = os2 })
	realOnBuy(p1, "seeds", { id = "Carrot", name = "Carrot seeds", cost = cost }, deal)
	os = setmetatable({ clock = function() return os2.clock() + 910 end }, { __index = os2 })
	local afterDeal = data.coins
	realOnBuy(p1, "seeds", { id = "Carrot", name = "Carrot seeds", cost = cost }, nil)
	os = setmetatable({ clock = function() return os2.clock() + 920 end }, { __index = os2 })
	data.coins = 0
	realOnBuy(p1, "seeds", { id = "Carrot", name = "Carrot seeds", cost = cost }, deal)
	os = os2
	print("deal: carrot cost", cost, "paid with deal", 1000 - afterDeal, "paid without", afterDeal - 0 > 0 and "ok" or "?", "broke player coins", data.coins, "deals used", used, "(want cost-3, coins 0, used 1)")
	data.coins = 500
	print("window prompts", n, "(want 8)")
end
do -- wilds trip: walk deep into the woods with a pet and let wolves come
	local Pet = require(servicesFolder.PetService)
	pcall(Pet.grantPet, p1, "Puppy")
	p1.Character.HumanoidRootPart.CFrame = CFrame.new(165, 3, 0)
	local realOs = os
	local shift = 0
	os = setmetatable({ clock = function() return realOs.clock() + shift end, time = function(t) if t then return realOs.time(t) end return realOs.time() + math.floor(shift) end }, { __index = realOs })
	local wolves, bars = 0, 0
	for step = 1, 160 do
		shift += 0.5
		for _, h in HEARTBEAT.handlers do h(0.5) end
		local w = WAITERS WAITERS = {}
		for _, item in w do if item.t <= 2 then RESUME(item.co) else table.insert(WAITERS, item) end end
		local q = QUEUE QUEUE = {}
		for _, item in q do if item.delay <= 2 then item.fn(table.unpack(item.args)) else table.insert(QUEUE, item) end end
		local n = 0
		for _, x in workspace:GetDescendants() do if x.Name == "Wolf" then n += 1 if x:FindFirstChild("Howl") then bars += 1 end end end
		wolves = math.max(wolves, n)
	end
	os = realOs
	local seeds, deep = 0, 0
	for _, x in workspace:GetDescendants() do if x.Name == "WildSeed" then seeds += 1 local pos = x.Position local r = math.sqrt(pos.X * pos.X + pos.Z * pos.Z) DIST = (DIST or "") .. math.floor(r) .. " " if r >= 156 then deep += 1 end end end
	local finds, closest = {}, 999
	for _, x in workspace:GetDescendants() do if x.Name == "WildSeed" or x.Name == "TreasureX" and x.Parent.Name ~= "TreasureX" then table.insert(finds, x.Position) end end
	for i = 1, #finds do for j = i + 1, #finds do local dd = Vector3.new(finds[i].X - finds[j].X, 0, finds[i].Z - finds[j].Z).Magnitude closest = math.min(closest, dd) end end
	print("finds", #finds, "closest two finds", math.floor(closest), "(want 22 or more)")
	local trees = 0
	for _, x in workspace:GetDescendants() do if x.Name == "Trunk" then trees += 1 end end
	print("seed distances", DIST) print("wilds trip: most wolves at once", wolves, "| seeds", seeds, "deep ones", deep, "| trees", trees)
	p1.Character.HumanoidRootPart.CFrame = CFrame.new(0, 3, 40)
end
do -- wilds quests: sights, trophies, ship parts, lost item, hermit, alpha
	local Quests = require(servicesFolder.WildsQuests)
	local Data = require(servicesFolder.DataService)
	local Config = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
	local data = Data.get(p1)
	local root = p1.Character.HumanoidRootPart
	local hum = p1.Character:FindFirstChildOfClass("Humanoid")
	local realOs = os
	local shift = 0
	os = setmetatable({ clock = function() return realOs.clock() + shift end, time = function(t) if t then return realOs.time(t) end return realOs.time() + math.floor(shift) end }, { __index = realOs })
	local function steps(n)
		for _ = 1, n do
			shift += 0.5
			hum.Health = 100
			for _, h in HEARTBEAT.handlers do h(0.5) end
			local w = WAITERS WAITERS = {}
			for _, item in w do if item.t <= 2 then RESUME(item.co) else table.insert(WAITERS, item) end end
			local q = QUEUE QUEUE = {}
			for _, item in q do if item.delay <= 2 then item.fn(table.unpack(item.args)) else table.insert(QUEUE, item) end end
		end
	end
	data.forageUntil = 0
	root.CFrame = CFrame.new(0, 3, 40) steps(3)
	print("quests selftest (items built, lost active, ship parts out)", Quests.selfTest())
	for _, site in Config.Wilds.Sites do
		root.CFrame = CFrame.new(site.X - 12, 3, site.Z) steps(2)
	end
	-- pick up every ship part and the lost item
	for _, spot in Quests.spots() do
		root.CFrame = CFrame.new(spot) steps(1)
	end
	-- the den: challenge the Alpha, then let pets win
	local den = Config.Wilds.Sites.Den
	root.CFrame = CFrame.new(den.X - 10, 3, den.Z + 8) steps(1)
	local asked = 0
	for _, x in workspace.WildsQuests:GetDescendants() do
		if x.ClassName == "ProximityPrompt" then asked += 1 x.Triggered:Fire(p1) end
	end
	local alpha = false
	for _, x in workspace:GetDescendants() do if x.Name == "Wolf" and x:FindFirstChildOfClass("PointLight") then alpha = true end end
	steps(400)
	root.CFrame = CFrame.new(0, 3, 40) steps(3)
	local s = 0 for _ in data.sights or {} do s += 1 end
	local pup = false for _, pet in data.pets do if pet.name == "Wolf Pup" then pup = true end end
	print("quests: prompts", asked, "(want 3) | alpha came out", alpha, "| sights", s, "(want 4 of 7) | ufo parts", data.ufoParts, "(want 3) | alpha wins", data.alphaWins, "wolf pup", pup, "| lost returned", data.lostReturned and data.lostReturned.Roy, "| shelf", (function() for _, x in workspace:GetDescendants() do if x.Name == "ExplorerShelf" then return #x:GetChildren() end end return false end)())
	for _, x in workspace.WildsQuests:GetDescendants() do
		if x.ClassName == "ProximityPrompt" then x.Triggered:Fire(p1) end
	end
	steps(4)
	do -- round two: campfire, crater, baby, fireflies, Bigfoot
		local dbg = Quests.debug()
		local Night = require(servicesFolder.NightService)
		local realNight = Night.isNight
		Night.isNight = function() return true end
		data.forageUntil = 0
		local camp = Config.Wilds.Sites.Camp1
		root.CFrame = CFrame.new(camp.X + 3, 3, camp.Z) steps(6)
		local safe = dbg.safe(p1, root)
		Quests.meteorLanded()
		dbg = Quests.debug()
		local craterAt = dbg.crater
		if craterAt then root.CFrame = CFrame.new(craterAt.X, 3, craterAt.Z) steps(2) end
		dbg.peek()
		local foot = Quests.debug().bigfoot
		if foot then root.CFrame = CFrame.new(foot.X + 10, 3, foot.Z) steps(2) end
		local flies = #Quests.debug().fireflies
		for i = 1, 5 do
			local f = Quests.debug().fireflies[1]
			if f then root.CFrame = CFrame.new(f.position.X, 3, f.position.Z) steps(1) end
		end
		local babyAt = Quests.debug().baby
		if babyAt then root.CFrame = CFrame.new(babyAt.X, 3, babyAt.Z) steps(2) end
		root.CFrame = CFrame.new(0, 3, 40) steps(3)
		Night.isNight = realNight
		local s2 = 0 for _ in data.sights or {} do s2 += 1 end
		print("round two: safe at camp", safe, "| crater", craterAt ~= nil, "star seeds", data.seeds.Starbloom, "(want 1) | bigfoot out", foot ~= nil, "| fireflies out", flies, "lanterns", data.decorStored and data.decorStored["Firefly Lantern"], "(want 1) | baby found", babyAt ~= nil, "saved", data.babiesSaved, "| sights", s2, "(want 6)")
	end
	print("quests after talking again: ufo fixed", data.ufoFixed, "antennae", data.wear and data.wear["Alien Antennae"], "hermit", data.hermit and data.hermit.day ~= nil)
	os = realOs
end
do -- game passes: buying one hands the pack over once
	local Data = require(servicesFolder.DataService)
	local Products = require(game:GetService("ReplicatedStorage").Shared.Products)
	local data = Data.get(p1)
	local before = data.coins
	local fired = 0
	for _, key in Products.PassKeys do
		for _, h in game:GetService("MarketplaceService").PromptGamePassPurchaseFinished.handlers do
			h(p1, Products[key].pass, true) h(p1, Products[key].pass, true) fired += 1
		end
	end
	print("passes: fired", fired, "(want 5) | starter", data.starterBought, "defender", data.defenderBought, "packs", data.packsOwned and data.packsOwned.RoyalPupPack, data.packsOwned and data.packsOwned.PartyBunnyPack, data.packsOwned and data.packsOwned.SillyMeteors, "| coins gained", data.coins - before, "(want 5000, not 10000)")
end
do -- weapon hotbar
	local Blaster = require(servicesFolder.BlasterService)
	local out = {}
	for _, w in { "none", "snow", "confetti", "water", "bogus" } do
		Blaster.select(p1, w)
		table.insert(out, Blaster.view(p1).weapon .. (p1.Character:FindFirstChild("WaterBlaster") and "+held" or ""))
	end
	Blaster.select(p1, "snow") Blaster.throwForFun(p1)
	local p2 = makePlayer(202, "Friend")
	local realOs2 = os
	os = setmetatable({ clock = function() return realOs2.clock() + 5 end }, { __index = realOs2 })
	Blaster.throwForFun(p1, 202)
	os = realOs2
	table.remove(PLAYERLIST) p2.Parent = nil
	print("weapons:", table.concat(out, " "), "(want none snow+held snow+held water+held water+held)")
end
do -- one pet out at a time: old saves keep only their best, equipping swaps
	local PetService = require(servicesFolder.PetService)
	local data = require(servicesFolder.DataService).get(p1)
	local saved = data.pets
	data.pets = {
		{ id = "a", name = "Bee", equipped = true },
		{ id = "b", name = "Tiger", equipped = true },
		{ id = "c", name = "Bunny", equipped = true },
	}
	local function out()
		local names = {}
		for _, pet in PetService.equipped(p1) do table.insert(names, pet.name) end
		return table.concat(names, "+")
	end
	local old = out()
	PetService.toggleEquip(p1, "a") local swapped = out()
	PetService.grantPet(p1, "Puppy") local granted = out()
	PetService.toggleEquip(p1, "a") local none = out()
	print("one pet: old save", old, "| swap", swapped, "| new pet", granted, "| put away", "[" .. none .. "]", "(want Tiger, Bee, Bee, [])")
	data.pets = saved
	PetService.refreshFollowers(p1)
end
if FUZZ then
	local Decor, Snacks, Emotes = require(sharedFolder.Decor), require(sharedFolder.Snacks), require(sharedFolder.Emotes)
	local firstKey = function(t) for k, v in t do if type(k) == "string" then return k end end end
	local argsets = { {}, { "x" }, { 1 }, { "buy" }, { firstKey(Decor.Pieces or Decor.Items or {}) or "Bench", "buy" }, { firstKey(Snacks.Items or Snacks.List or {}) or "Ice Cream" }, { "Carrot" }, { 101 }, { true } }
	for _, r in RS:GetDescendants() do
		if r.ClassName == "RemoteEvent" then
			for _, args in argsets do
				for _, h in r.OnServerEvent.handlers do
					WAITS = 0
					local co = coroutine.create(h)
					local okf, errf = coroutine.resume(co, p1, table.unpack(args))
					if not okf then print("REMOTE ERROR", r.Name, tostring(args[1]), errf, debug.traceback(co)) end
					for i = 1, 3 do local hb = HEARTBEAT.handlers for _, hh in hb do pcall(hh, 0.3) end end
				end
			end
		end
	end
end
print("warnings", #WARNINGS, "task errors", TASKERRORS and #TASKERRORS or 0, "parts", COUNT.Part)
