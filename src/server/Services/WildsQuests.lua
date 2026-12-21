-- Things to do deep in the Wilds, on top of foraging (see WildsService.lua):
--   1. Lost and found: a mall vendor loses something in the woods. Carry it
--      home past the wolves (same carry-home rule as seeds) for a reward.
--   2. Crashed UFO: bring three ship parts home, then fix the little alien's
--      saucer. First fix gives a pet hat.
--   3. Hermit's cabin: one small quest a day.
--   4. Wolf den: challenge the Alpha Wolf. First win gives the Wolf Pup pet,
--      which can only be earned here.
--   6. Explorer trophies: get close to a sight (UFO, cabin, den, abandoned
--      garden), then make it home alive, and a little model of it goes on a
--      shelf by your garden. Bragging rights only: no Coins.
--   5. Abandoned garden: an overgrown old garden with glowing mushrooms.
--      Scenery only; players near it sometimes hear a faint child's laugh
--      (played on their own device by client/Wilds.client.lua).
-- Rewards lean on collectibles; Coin rewards are small on purpose.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Seeds = require(ReplicatedStorage.Shared.Seeds)
local Gnomes = require(ReplicatedStorage.Shared.Gnomes)

local WildsQuests = {}

local DataService, onChanged, notify, WildsService, PetService, CosmeticsService, GnomeService, World, PlotService
local W = GameConfig.Wilds
local rng = Random.new()
local folder
local carry = {} -- [Player] = { parts = number, model = Model? } things carried but not home yet

local rgb = Color3.fromRGB
local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder upright
local GOLD = rgb(255, 215, 0)

-- Building helpers -------------------------------------------------------------
local function P(parent, shape, size, cf, color, material, solid)
	local p = Instance.new("Part")
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.CanTouch = false
	p.Size = size
	p.CFrame = typeof(cf) == "Vector3" and CFrame.new(cf) or cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sign(part, text, color, height, range, width)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width or 8, 1.5)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = range
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

local function prompt(part, action, object, range)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = range or 12
	p.RequiresLineOfSight = false
	p.Parent = part
	return p
end

local function model(name)
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function first(m)
	return m:FindFirstChildWhichIsA("BasePart")
end

-- Finishes a model built around the origin by moving the whole thing to `cf`.
local function place(m, cf)
	m.WorldPivot = CFrame.new() -- no PrimaryPart: a turned first part must not turn the whole model
	m:PivotTo(cf)
	m.Parent = folder
	return m
end

-- Lost and found: the things themselves ------------------------------------------
local ITEMS = {}

ITEMS["Straw Hat"] = function(m) -- the same hat Rancher Roy wears
	local straw = rgb(232, 200, 105)
	P(m, "Cyl", Vector3.new(0.2, 3.6, 3.6), CFrame.new(0, 0, 0) * UP, straw, Enum.Material.Fabric)
	P(m, "Cyl", Vector3.new(0.3, 1.95, 1.95), CFrame.new(0, 0.25, 0) * UP, rgb(170, 50, 40))
	P(m, "Cyl", Vector3.new(1, 1.8, 1.8), CFrame.new(0, 0.6, 0) * UP, straw, Enum.Material.Fabric)
end

ITEMS["Top Secret Briefcase"] = function(m)
	local black = rgb(25, 25, 30)
	P(m, "Block", Vector3.new(3, 2, 0.8), CFrame.new(0, 0, 0), black, Enum.Material.Metal)
	P(m, "Block", Vector3.new(1.2, 0.2, 0.25), CFrame.new(0, 1.35, 0), rgb(90, 90, 100), Enum.Material.Metal) -- handle
	for _, side in { -1, 1 } do
		P(m, "Block", Vector3.new(0.2, 0.4, 0.25), CFrame.new(side * 0.5, 1.15, 0), rgb(90, 90, 100), Enum.Material.Metal)
		P(m, "Block", Vector3.new(0.35, 0.35, 0.1), CFrame.new(side * 0.9, 0.55, 0.42), GOLD, Enum.Material.Metal) -- locks
	end
	P(m, "Block", Vector3.new(2.2, 0.55, 0.06), CFrame.new(0, -0.2, 0.42) * CFrame.Angles(0, 0, math.rad(-12)), rgb(220, 30, 30)) -- red TOP SECRET stamp
end

ITEMS["Sparkly Shoe"] = function(m)
	local pink = rgb(255, 90, 170)
	P(m, "Block", Vector3.new(1, 0.35, 2.6), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(-14), 0, 0), pink, Enum.Material.Glass) -- sole
	P(m, "Block", Vector3.new(1, 0.9, 1), CFrame.new(0, 0.5, -0.95), pink, Enum.Material.Glass) -- toe
	P(m, "Block", Vector3.new(1, 1.2, 0.3), CFrame.new(0, 0.2, 1.25), pink, Enum.Material.Glass) -- back
	P(m, "Cyl", Vector3.new(1.5, 0.3, 0.3), CFrame.new(0, -0.6, 1.2) * UP, rgb(255, 255, 255)) -- high heel
	local gem = P(m, "Ball", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 1.0, -0.95), GOLD, Enum.Material.Neon)
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = rgb(255, 200, 240)
	sparkles.Parent = gem
end

local Mall = nil -- filled in start (vendor places)
local LOST = {
	{ vendor = "Rancher Roy", who = "Roy", item = "Straw Hat", icon = "🤠", thanks = "Yeehaw! My head was getting sunburnt!" },
	{ vendor = "Agent Thorn", who = "Thorn", item = "Top Secret Briefcase", icon = "💼", thanks = "You saw nothing. Especially not my sandwich in there." },
	{ vendor = "Stylist Starla", who = "Starla", item = "Sparkly Shoe", icon = "👠", thanks = "My shoe! I have been hopping all day, darling!" },
}
local lost = nil -- { def, model, spot = { position }, holder = Player?, marker = Part }
local lostIndex = 0

local function buildItem(name, cf)
	local m = model(name)
	ITEMS[name](m)
	return place(m, cf)
end

-- Shows a carried thing floating over the player's head.
local function showCarried(player, name)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local state = carry[player]
	if not root or not state then
		return
	end
	if state.model then
		state.model:Destroy()
	end
	local m = model("Carried")
	ITEMS[name](m)
	m.WorldPivot = CFrame.new()
	m:ScaleTo(0.7)
	m:PivotTo(root.CFrame * CFrame.new(0, 4.4, 0))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = root, p
			weld.Parent = p
		end
	end
	m.Parent = character
	state.model = m
end

local function dropLostInWoods()
	local position = WildsService.freeSpot(W.Inner + W.SeedDeep + 6, W.Outer - 6, 1.6)
	lost.spot = { position = position }
	table.insert(WildsService.extra, lost.spot)
	lost.model = buildItem(lost.def.item, CFrame.new(position) * CFrame.Angles(0, rng:NextNumber() * 6, math.rad(12)))
	sign(first(lost.model), ("%s %s's %s"):format(lost.def.icon, lost.def.who, lost.def.item), GOLD, 3.5, 45, 11)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 12
	light.Brightness = 1.2
	light.Parent = first(lost.model)
end

local function clearLostSpot()
	if lost and lost.spot then
		local index = table.find(WildsService.extra, lost.spot)
		if index then
			table.remove(WildsService.extra, index)
		end
		lost.spot = nil
	end
	if lost and lost.model then
		lost.model:Destroy()
		lost.model = nil
	end
end

local function loseNext()
	if lost then
		return
	end
	lostIndex = lostIndex % #LOST + 1
	local def = LOST[lostIndex]
	lost = { def = def }
	-- A "!" over the vendor, seen from across the plaza.
	local marker = P(folder, "Block", Vector3.new(1, 1, 1), def.at + Vector3.new(0, 9, 0), GOLD)
	marker.Transparency = 1
	sign(marker, ("❗ Lost: %s"):format(def.item), rgb(255, 230, 90), 0, 70, 12)
	lost.marker = marker
	if def.who == "Roy" then
		World.setRoyHat(false)
	end
	dropLostInWoods()
	for _, player in Players:GetPlayers() do
		notify(player, ("%s lost a %s in the Wilds! Find it and carry it home."):format(def.vendor, def.item), rgb(255, 230, 90))
	end
end

local function lostDelivered(player)
	local def = lost.def
	local data = DataService.get(player)
	if lost.marker then
		lost.marker:Destroy()
	end
	if def.who == "Roy" then
		World.setRoyHat(true)
	end
	lost = nil
	task.delay(W.LostEvery, loseNext)
	if not data then
		return
	end
	data.coins += W.LostCoins
	data.lostReturned = data.lostReturned or {}
	data.lostReturned[def.who] = true
	notify(player, ("%s: \"%s\"  +%d Coins"):format(def.vendor, def.thanks, W.LostCoins), rgb(120, 255, 140), true)
	local all = true
	for _, other in LOST do
		all = all and data.lostReturned[other.who] == true
	end
	if all then
		CosmeticsService.grantWear(player, "Straw Hat") -- does nothing if already owned
	end
	onChanged(player)
end

-- Crashed UFO ----------------------------------------------------------------------
local shipParts = {} -- { model, position }
local ufo = {} -- { saucer = Model, alien = Model, home = CFrame, busy = bool }

local SHIP_PARTS = {
	function(m) -- antenna dish
		P(m, "Cyl", Vector3.new(0.3, 2.2, 2.2), CFrame.new(0, 0, 0) * UP, rgb(170, 175, 190), Enum.Material.Metal)
		P(m, "Cyl", Vector3.new(1.6, 0.25, 0.25), CFrame.new(0, 0.8, 0) * UP, rgb(120, 125, 140), Enum.Material.Metal)
		P(m, "Ball", Vector3.new(0.7, 0.7, 0.7), CFrame.new(0, 1.7, 0), rgb(90, 230, 255), Enum.Material.Neon)
	end,
	function(m) -- engine
		P(m, "Cyl", Vector3.new(2, 1.6, 1.6), CFrame.new(0, 0, 0), rgb(120, 125, 140), Enum.Material.Metal)
		P(m, "Cyl", Vector3.new(0.4, 1.9, 1.9), CFrame.new(1.1, 0, 0), rgb(90, 230, 255), Enum.Material.Neon)
		P(m, "Cyl", Vector3.new(0.3, 1.9, 1.9), CFrame.new(-0.6, 0, 0), rgb(170, 175, 190), Enum.Material.Metal)
	end,
	function(m) -- steering wheel
		P(m, "Cyl", Vector3.new(0.3, 2.4, 2.4), CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(90, 230, 255), Enum.Material.Neon)
		P(m, "Cyl", Vector3.new(0.34, 1.7, 1.7), CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(40, 45, 60), Enum.Material.Metal)
		P(m, "Block", Vector3.new(2.2, 0.3, 0.3), CFrame.new(0, 0, 0), rgb(170, 175, 190), Enum.Material.Metal)
		P(m, "Block", Vector3.new(0.3, 2.2, 0.3), CFrame.new(0, 0, 0), rgb(170, 175, 190), Enum.Material.Metal)
	end,
}

local function spawnShipPart(kind)
	local position = WildsService.freeSpot(W.Inner + W.SeedDeep, W.Outer - 6, 1.8)
	local m = model("ShipPart")
	SHIP_PARTS[kind](m)
	place(m, CFrame.new(position))
	sign(first(m), "🛸 Ship part", rgb(120, 230, 255), 3, 40, 7)
	local light = Instance.new("PointLight")
	light.Color = rgb(90, 230, 255)
	light.Range = 12
	light.Parent = first(m)
	local entry = { model = m, position = position, kind = kind }
	table.insert(shipParts, entry)
	table.insert(WildsService.extra, entry)
end

local function buildSaucer(m)
	local grey = rgb(150, 155, 170)
	P(m, "Cyl", Vector3.new(1.6, 15, 15), CFrame.new(0, 0, 0) * UP, grey, Enum.Material.Metal, true) -- hull
	P(m, "Cyl", Vector3.new(0.8, 10, 10), CFrame.new(0, -1.1, 0) * UP, rgb(100, 105, 120), Enum.Material.Metal)
	local dome = P(m, "Ball", Vector3.new(7, 5.5, 7), CFrame.new(0, 1.2, 0), rgb(150, 230, 255), Enum.Material.Glass)
	dome.Transparency = 0.45
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		P(m, "Ball", Vector3.new(0.9, 0.9, 0.9), CFrame.new(math.cos(a) * 6.4, 0.6, math.sin(a) * 6.4), i % 2 == 0 and rgb(120, 255, 140) or rgb(255, 80, 80), Enum.Material.Neon)
	end
end

local function buildAlien(m)
	local green = rgb(120, 220, 110)
	P(m, "Ball", Vector3.new(1.6, 2, 1.6), CFrame.new(0, 0, 0), green) -- body
	P(m, "Ball", Vector3.new(2.3, 2.1, 2.3), CFrame.new(0, 1.7, 0), green) -- big head
	for _, side in { -1, 1 } do
		P(m, "Ball", Vector3.new(0.7, 0.95, 0.3), CFrame.new(side * 0.5, 1.8, -1.0) * CFrame.Angles(0, 0, side * math.rad(-18)), rgb(15, 15, 20), Enum.Material.Glass) -- eyes
		P(m, "Block", Vector3.new(0.1, 0.9, 0.1), CFrame.new(side * 0.5, 3.0, 0) * CFrame.Angles(0, 0, -side * math.rad(15)), rgb(60, 160, 70))
		P(m, "Ball", Vector3.new(0.35, 0.35, 0.35), CFrame.new(side * 0.63, 3.5, 0), rgb(120, 255, 120), Enum.Material.Neon)
		P(m, "Block", Vector3.new(0.3, 1.2, 0.3), CFrame.new(side * 0.95, 0.1, 0) * CFrame.Angles(0, 0, side * math.rad(20)), green) -- arms
		P(m, "Block", Vector3.new(0.4, 0.9, 0.4), CFrame.new(side * 0.4, -1.3, 0), green) -- legs
	end
end

local function buildUfoSite()
	local at = W.Sites.Ufo
	-- Scorched crater.
	P(folder, "Cyl", Vector3.new(0.3, 26, 26), CFrame.new(at.X, 0.12, at.Z) * UP, rgb(45, 38, 32), Enum.Material.Slate)
	local saucer = model("CrashedUFO")
	buildSaucer(saucer)
	ufo.home = CFrame.new(at.X, 2.6, at.Z) * CFrame.Angles(math.rad(16), 0.6, math.rad(-9)) -- nose down in the dirt
	place(saucer, ufo.home)
	ufo.saucer = saucer
	local smoke = Instance.new("Smoke")
	smoke.Color = rgb(70, 70, 75)
	smoke.Opacity = 0.35
	smoke.RiseVelocity = 6
	smoke.Size = 3
	smoke.Parent = first(saucer)
	ufo.smoke = smoke
	local alien = model("LostAlien")
	buildAlien(alien)
	ufo.alienHome = CFrame.new(at.X + 9.5, 1.9, at.Z + 4) * CFrame.Angles(0, math.rad(200), 0)
	place(alien, ufo.alienHome)
	ufo.alien = alien
	sign(first(alien), "Lost Alien", rgb(140, 255, 140), 4.4, 30, 6)
	local ask = prompt(first(alien), "Fix the ship", "Lost Alien", 13)
	ask.Triggered:Connect(function(player)
		local data = DataService.get(player)
		if not data or ufo.busy then
			return
		end
		local have = data.ufoParts or 0
		if have < W.ShipParts then
			notify(player, ("Bleep! Bring home %d ship parts first (you have %d). They glow blue in the woods."):format(W.ShipParts, have), rgb(140, 255, 140), true)
			return
		end
		data.ufoParts = 0
		data.ufoFixed = (data.ufoFixed or 0) + 1
		if not CosmeticsService.grantWear(player, "Alien Antennae") then
			data.coins += W.UfoCoins
			notify(player, ("Bleep bloop! Thank you, Earth friend! +%d Coins"):format(W.UfoCoins), rgb(140, 255, 140), true)
		else
			notify(player, "Bleep bloop! Thank you, Earth friend! Your pets got Alien Antennae!", rgb(140, 255, 140), true)
		end
		onChanged(player)
		-- The alien hops in and the saucer wobbles off into the sky. A while
		-- later it crashes again (it is not a very good pilot).
		ufo.busy = true
		ask.Enabled = false
		task.spawn(function()
			ufo.smoke.Enabled = false
			ufo.alien:PivotTo(CFrame.new(0, -60, 0))
			local level = CFrame.new(ufo.home.Position)
			for step = 1, 60 do
				local t = step / 60
				ufo.saucer:PivotTo(level * CFrame.new(0, t * t * 140, 0) * CFrame.Angles(math.sin(step * 0.6) * 0.12, step * 0.25, 0))
				task.wait(0.05)
			end
			ufo.saucer:PivotTo(CFrame.new(0, -80, 0))
			task.wait(45)
			ufo.saucer:PivotTo(ufo.home)
			ufo.alien:PivotTo(ufo.alienHome)
			ufo.smoke.Enabled = true
			ufo.busy = false
			ask.Enabled = true
		end)
	end)
end

-- Hermit's cabin -------------------------------------------------------------------
local function hermitQuests()
	local list = {}
	for i = 1, 3 do
		local crop = Seeds.Order[i]
		if crop then
			table.insert(list, { kind = "crop", crop = crop, need = 5, text = ("Bring me 5 %s crops from your garden."):format(crop) })
		end
		table.insert(list, { kind = "wolf", need = 2 + i, text = ("Scare off %d wolves for me."):format(2 + i) })
	end
	return list
end
local HERMIT = hermitQuests()

local function today()
	return os.time() // 86400
end

local function hermitState(data)
	local day = today()
	if not data.hermit or data.hermit.day ~= day then
		data.hermit = { day = day, progress = 0, done = false, total = data.hermit and data.hermit.total or 0 }
	end
	return data.hermit, HERMIT[day % #HERMIT + 1]
end

local function talkToHermit(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local state, quest = hermitState(data)
	local brown = rgb(230, 190, 130)
	if state.done then
		notify(player, "Hermit: \"That's all for today. Come back tomorrow, young'un.\"", brown, true)
		return
	end
	local progress = state.progress
	if quest.kind == "crop" then
		progress = 0
		for _, crop in data.backpack or {} do
			if crop.seed == quest.crop then
				progress += 1
			end
		end
	end
	if progress < quest.need then
		notify(player, ("Hermit: \"%s\" (%d of %d)"):format(quest.text, math.min(progress, quest.need), quest.need), brown, true)
		return
	end
	if quest.kind == "crop" then
		local left = quest.need
		for i = #data.backpack, 1, -1 do
			if left > 0 and data.backpack[i].seed == quest.crop then
				table.remove(data.backpack, i)
				left -= 1
			end
		end
	end
	state.done = true
	state.total += 1
	data.coins += W.HermitCoins
	notify(player, ("Hermit: \"Well I'll be! Thank you kindly.\"  +%d Coins"):format(W.HermitCoins), rgb(120, 255, 140), true)
	if state.total % W.HermitGnomeEvery == 0 then
		GnomeService.give(player, Gnomes.roll(rng), "The Hermit carved you a gnome!")
	end
	onChanged(player)
end

local function buildCabin()
	local at = W.Sites.Cabin
	local face = CFrame.lookAt(Vector3.new(at.X, 0, at.Z), Vector3.new(0, 0, 0)) -- door faces the gardens
	local m = model("HermitCabin")
	m.Parent = folder
	local log = rgb(110, 75, 45)
	local function add(shape, size, offset, color, material, solid)
		return P(m, shape, size, face * offset, color, material, solid)
	end
	add("Block", Vector3.new(14, 0.4, 12), CFrame.new(0, 0.2, 4), rgb(95, 70, 50), Enum.Material.WoodPlanks, true) -- floor and porch
	add("Block", Vector3.new(14, 8, 1), CFrame.new(0, 4.4, 7.5), log, Enum.Material.Wood, true) -- back wall
	for _, side in { -1, 1 } do
		add("Block", Vector3.new(1, 8, 8), CFrame.new(side * 6.5, 4.4, 4), log, Enum.Material.Wood, true)
		add("Block", Vector3.new(4.5, 8, 1), CFrame.new(side * 4.75, 4.4, 0.5), log, Enum.Material.Wood, true) -- front wall, door gap in the middle
		add("Block", Vector3.new(9.5, 0.6, 11), CFrame.new(side * 3.9, 10.2, 4) * CFrame.Angles(0, 0, side * math.rad(-28)), rgb(70, 50, 40), Enum.Material.WoodPlanks) -- roof
		add("Block", Vector3.new(0.5, 4, 0.5), CFrame.new(side * 6.5, 2.4, -1.6), log, Enum.Material.Wood) -- porch posts
	end
	add("Block", Vector3.new(5, 2.5, 1), CFrame.new(0, 7.2, 0.5), log, Enum.Material.Wood) -- over the door
	add("Block", Vector3.new(1.6, 5, 1.6), CFrame.new(4.5, 12, 6), rgb(120, 120, 125), Enum.Material.Cobblestone) -- chimney
	local window = add("Block", Vector3.new(2.2, 2.2, 0.2), CFrame.new(4.75, 4.8, -0.05), rgb(255, 200, 110), Enum.Material.Neon) -- warm lit window
	local glow = Instance.new("PointLight")
	glow.Color = rgb(255, 190, 110)
	glow.Range = 18
	glow.Parent = window
	-- Woodpile and chopping stump.
	for i = 0, 2 do
		add("Cyl", Vector3.new(3, 1, 1), CFrame.new(-9.5, 0.5 + i * 0.9, 3 + (i % 2) * 0.3) * CFrame.Angles(0, math.pi / 2, 0), rgb(140, 100, 60), Enum.Material.Wood)
	end
	add("Cyl", Vector3.new(1.4, 2.2, 2.2), CFrame.new(-9, 0.7, -2) * UP, rgb(140, 100, 60), Enum.Material.Wood)
	-- The Hermit on his porch: green coat, long white beard, floppy brown hat.
	local skin = rgb(240, 195, 150)
	local base = CFrame.new(0, 0.4, -1.8) * CFrame.Angles(0, math.pi, 0)
	add("Block", Vector3.new(1, 2, 1), base * CFrame.new(-0.5, 1, 0), rgb(80, 60, 45))
	add("Block", Vector3.new(1, 2, 1), base * CFrame.new(0.5, 1, 0), rgb(80, 60, 45))
	local torso = add("Block", Vector3.new(2, 2, 1), base * CFrame.new(0, 3, 0), rgb(60, 100, 60), Enum.Material.Fabric)
	add("Block", Vector3.new(1, 2, 1), base * CFrame.new(-1.5, 3, 0), rgb(60, 100, 60), Enum.Material.Fabric)
	add("Block", Vector3.new(1, 2, 1), base * CFrame.new(1.5, 3, 0), rgb(60, 100, 60), Enum.Material.Fabric)
	add("Ball", Vector3.new(1.6, 1.6, 1.6), base * CFrame.new(0, 4.8, 0), skin)
	add("Block", Vector3.new(1.2, 1.5, 0.5), base * CFrame.new(0, 3.9, 0.7), rgb(245, 245, 245), Enum.Material.Fabric) -- beard
	for _, side in { -1, 1 } do
		add("Block", Vector3.new(0.25, 0.25, 0.1), base * CFrame.new(side * 0.35, 4.95, 0.75), rgb(30, 30, 30))
	end
	add("Cyl", Vector3.new(0.2, 3, 3), base * CFrame.new(0, 5.55, 0) * UP, rgb(110, 80, 50), Enum.Material.Fabric) -- hat
	add("Cyl", Vector3.new(0.9, 1.6, 1.6), base * CFrame.new(0, 6, 0) * UP, rgb(110, 80, 50), Enum.Material.Fabric)
	add("Cyl", Vector3.new(5.2, 0.3, 0.3), base * CFrame.new(1.9, 2.6, 0.4) * UP, rgb(140, 100, 60), Enum.Material.Wood) -- walking stick
	sign(torso, "Hermit", rgb(255, 240, 170), 4.6, 30, 5)
	local ask = prompt(torso, "Daily quest", "Hermit", 13)
	ask.Triggered:Connect(talkToHermit)
end

-- Wolf den -------------------------------------------------------------------------
local alphaRest = {} -- [Player] = os.clock() time they may challenge again

local function buildDen()
	local at = W.Sites.Den
	local face = CFrame.lookAt(Vector3.new(at.X, 0, at.Z), Vector3.new(0, 0, 0))
	local m = model("WolfDen")
	m.Parent = folder
	local rock = rgb(85, 85, 92)
	local function add(shape, size, offset, color, material, solid)
		return P(m, shape, size, face * offset, color, material or Enum.Material.Slate, solid)
	end
	add("Ball", Vector3.new(24, 18, 20), CFrame.new(0, 3, 9), rock, nil, true) -- the hill
	add("Ball", Vector3.new(12, 12, 12), CFrame.new(-11, 1, 6), rgb(75, 75, 82), nil, true)
	add("Ball", Vector3.new(11, 10, 11), CFrame.new(11, 0.5, 6), rgb(95, 95, 100), nil, true)
	local mouth = add("Ball", Vector3.new(9, 9, 5), CFrame.new(0, 2.4, 0.2), rgb(8, 8, 10), Enum.Material.SmoothPlastic) -- the dark way in
	for _, side in { -1, 1 } do -- red eyes in the dark
		add("Ball", Vector3.new(0.6, 0.6, 0.6), CFrame.new(side * 0.8, 3.4, -2.2), rgb(255, 50, 40), Enum.Material.Neon)
		-- Bones by the door.
		add("Cyl", Vector3.new(2.2, 0.35, 0.35), CFrame.new(side * 5, 0.3, -5) * CFrame.Angles(0, side * 0.9, 0), rgb(240, 235, 220), Enum.Material.SmoothPlastic)
		add("Ball", Vector3.new(0.6, 0.6, 0.6), CFrame.new(side * 5 + 1, 0.3, -5.9 * 1), rgb(240, 235, 220), Enum.Material.SmoothPlastic)
	end
	sign(mouth, "🐺 Wolf Den", rgb(255, 110, 90), 7, 40, 8)
	local ask = prompt(mouth, "Challenge the Alpha", "Wolf Den", 16)
	ask.Triggered:Connect(function(player)
		local wait = (alphaRest[player] or 0) - os.clock()
		if wait > 0 then
			notify(player, ("The Alpha is licking its wounds. Come back in %d:%02d."):format(wait // 60, wait % 60), rgb(255, 160, 120))
			return
		end
		local out = (face * CFrame.new(0, 0, -6)).Position
		local ok, why = WildsService.spawnAlpha(player, out)
		if ok then
			notify(player, "AWOOOO! The ALPHA WOLF is out! Keep moving and let your pets fight!", rgb(255, 90, 70), true)
		else
			notify(player, why, rgb(255, 160, 120))
		end
	end)
end

-- Abandoned garden ---------------------------------------------------------------------
-- Pro Sound Effects library on Roblox (creator 7462895450), checked by name:
-- "Child Laughs 2", "Child Laughs 3", "Child Laughs 5" (one second each).
local LAUGHS = { 9113785260, 9113785343, 9113785443 }

local function mushroom(parent, position, scale, color)
	P(parent, "Cyl", Vector3.new(1.2 * scale, 0.35 * scale, 0.35 * scale), CFrame.new(position + Vector3.new(0, 0.6 * scale, 0)) * UP, rgb(235, 235, 215))
	local cap = P(parent, "Ball", Vector3.new(1.5 * scale, 0.8 * scale, 1.5 * scale), CFrame.new(position + Vector3.new(0, 1.3 * scale, 0)), color, Enum.Material.Neon)
	return cap
end

local function buildGarden()
	local at = W.Sites.Garden
	local centre = Vector3.new(at.X, 0, at.Z)
	local m = model("AbandonedGarden")
	m.Parent = folder
	local old = rgb(95, 85, 75)
	-- Dead soil tiles, some cracked and sunk.
	for row = -1, 1 do
		for col = -1, 1 do
			local tilt = CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), 0, math.rad(rng:NextNumber(-4, 4)))
			P(m, "Block", Vector3.new(5, 0.5, 5), CFrame.new(centre + Vector3.new(col * 6, 0.15, row * 6)) * tilt, rgb(60, 48, 40), Enum.Material.Ground)
			if (row + col) % 2 == 0 then -- a withered plant
				P(m, "Block", Vector3.new(0.25, 1.6, 0.25), CFrame.new(centre + Vector3.new(col * 6, 1, row * 6)) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-30, 30))), rgb(90, 80, 50), Enum.Material.Grass)
			end
		end
	end
	-- A broken fence: posts lean, rails are missing or fallen.
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local spot = centre + Vector3.new(math.cos(a) * 13, 0, math.sin(a) * 13)
		if i % 5 ~= 3 then
			local lean = CFrame.Angles(math.rad(rng:NextNumber(-22, 22)), a, math.rad(rng:NextNumber(-22, 22)))
			P(m, "Block", Vector3.new(0.6, 3.4, 0.6), CFrame.new(spot + Vector3.new(0, 1.5, 0)) * lean, old, Enum.Material.Wood)
		end
		if i % 3 == 0 then
			P(m, "Block", Vector3.new(4.6, 0.3, 0.4), CFrame.new(spot + Vector3.new(0, i % 2 == 0 and 0.25 or 1.8, 0)) * CFrame.Angles(0, -a + math.pi / 2, math.rad(rng:NextNumber(-12, 12))), old, Enum.Material.Wood)
		end
	end
	-- The scarecrow fell over long ago.
	local lying = CFrame.new(centre + Vector3.new(7.5, 0.6, -3)) * CFrame.Angles(0, 0.7, math.rad(84))
	P(m, "Block", Vector3.new(0.4, 6, 0.4), lying, old, Enum.Material.Wood)
	P(m, "Block", Vector3.new(4.2, 0.35, 0.35), lying * CFrame.new(0, 1.6, 0), old, Enum.Material.Wood)
	P(m, "Block", Vector3.new(1.8, 2.2, 0.9), lying * CFrame.new(0, 1.1, 0), rgb(110, 70, 60), Enum.Material.Fabric)
	P(m, "Ball", Vector3.new(1.5, 1.5, 1.5), lying * CFrame.new(0, 3, 0), rgb(200, 175, 120), Enum.Material.Fabric)
	P(m, "Cyl", Vector3.new(0.2, 2.4, 2.4), lying * CFrame.new(0, 3.9, 0) * UP, rgb(120, 95, 55), Enum.Material.Fabric)
	-- Weeds and vines.
	for _ = 1, 26 do
		local a, d = rng:NextNumber() * math.pi * 2, rng:NextNumber(2, 17)
		local h = rng:NextNumber(1, 2.6)
		P(m, "Block", Vector3.new(0.2, h, 0.2), CFrame.new(centre + Vector3.new(math.cos(a) * d, h / 2, math.sin(a) * d)) * CFrame.Angles(math.rad(rng:NextNumber(-25, 25)), 0, math.rad(rng:NextNumber(-25, 25))), rgb(60, 95, 55), Enum.Material.Grass)
	end
	-- Glowing mushrooms in and around it, in little clumps.
	local glows = { rgb(90, 255, 200), rgb(120, 200, 255), rgb(190, 120, 255), rgb(140, 255, 120) }
	for clump = 1, 16 do
		local a, d = rng:NextNumber() * math.pi * 2, rng:NextNumber(1, 20)
		local spot = centre + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local color = glows[clump % #glows + 1]
		local cap
		for n = 1, 3 do
			cap = mushroom(m, spot + Vector3.new(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-1.2, 1.2)), rng:NextNumber(0.6, 1.5) * (n == 1 and 1.3 or 1), color)
		end
		if clump % 2 == 0 then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 9
			light.Brightness = 0.8
			light.Parent = cap
		end
	end
	-- The spot the laugh seems to come from. Each player's own device
	-- decides when to play it, so nobody else hears it.
	local heart = P(m, "Block", Vector3.new(1, 1, 1), CFrame.new(centre + Vector3.new(0, 3, 0)), rgb(0, 0, 0))
	heart.Transparency = 1
	heart.Name = "Whisper"
	for i, id in LAUGHS do
		local s = Instance.new("Sound")
		s.Name = "Laugh" .. i
		s.SoundId = "rbxassetid://" .. id
		s.Volume = 0.18 -- faint
		s.RollOffMinDistance = 20
		s.RollOffMaxDistance = 70
		s.Parent = heart
	end
	CollectionService:AddTag(heart, "AbandonedGarden")
end

-- Explorer trophies -------------------------------------------------------------------
local SIGHTS = {
	{ key = "Garden", name = "The Abandoned Garden" },
	{ key = "Ufo", name = "The Crashed UFO" },
	{ key = "Cabin", name = "The Hermit's Cabin" },
	{ key = "Den", name = "The Wolf Den" },
}
local SEE_RANGE = 28 -- studs from a sight to count as having seen it
local explorerShelves = {} -- [Player] = Model

-- A tiny copy of each sight, built around `at` (the top of the shelf).
local MINI = {}
MINI.Garden = function(m, at)
	P(m, "Block", Vector3.new(1.3, 0.15, 1.3), at + Vector3.new(0, 0.08, 0), rgb(60, 48, 40), Enum.Material.Ground)
	P(m, "Cyl", Vector3.new(0.5, 0.14, 0.14), CFrame.new(at + Vector3.new(0, 0.35, 0)) * UP, rgb(235, 235, 215))
	P(m, "Ball", Vector3.new(0.6, 0.35, 0.6), at + Vector3.new(0, 0.65, 0), rgb(90, 255, 200), Enum.Material.Neon)
	P(m, "Block", Vector3.new(0.1, 0.7, 0.1), CFrame.new(at + Vector3.new(0.5, 0.4, 0.5)) * CFrame.Angles(0, 0, 0.3), rgb(95, 85, 75), Enum.Material.Wood)
end
MINI.Ufo = function(m, at)
	local tilt = CFrame.new(at + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0.3, 0, -0.15)
	P(m, "Cyl", Vector3.new(0.22, 1.5, 1.5), tilt * UP, rgb(150, 155, 170), Enum.Material.Metal)
	local dome = P(m, "Ball", Vector3.new(0.75, 0.6, 0.75), tilt * CFrame.new(0, 0.2, 0), rgb(150, 230, 255), Enum.Material.Glass)
	dome.Transparency = 0.4
	P(m, "Ball", Vector3.new(0.18, 0.18, 0.18), tilt * CFrame.new(0.6, 0.1, 0), rgb(120, 255, 140), Enum.Material.Neon)
end
MINI.Cabin = function(m, at)
	P(m, "Block", Vector3.new(1.2, 0.8, 1), at + Vector3.new(0, 0.4, 0), rgb(110, 75, 45), Enum.Material.Wood)
	for _, side in { -1, 1 } do
		P(m, "Block", Vector3.new(0.85, 0.1, 1.15), CFrame.new(at + Vector3.new(side * 0.32, 1.0, 0)) * CFrame.Angles(0, 0, side * math.rad(-32)), rgb(70, 50, 40), Enum.Material.WoodPlanks)
	end
	P(m, "Block", Vector3.new(0.3, 0.3, 0.05), at + Vector3.new(0.25, 0.45, -0.52), rgb(255, 200, 110), Enum.Material.Neon)
end
MINI.Den = function(m, at)
	P(m, "Ball", Vector3.new(1.6, 1.3, 1.4), at + Vector3.new(0, 0.3, 0), rgb(85, 85, 92), Enum.Material.Slate)
	P(m, "Ball", Vector3.new(0.7, 0.7, 0.4), at + Vector3.new(0, 0.3, -0.6), rgb(8, 8, 10))
	for _, side in { -1, 1 } do
		P(m, "Ball", Vector3.new(0.1, 0.1, 0.1), at + Vector3.new(side * 0.12, 0.42, -0.8), rgb(255, 50, 40), Enum.Material.Neon)
	end
end

local function sightCount(data)
	local n = 0
	for _, sight in SIGHTS do
		if data.sights and data.sights[sight.key] then
			n += 1
		end
	end
	return n
end

-- The Explorer shelf: a small table by the garden, next to the Trophy Jars.
local function buildShelf(player)
	local old = explorerShelves[player]
	if old then
		old:Destroy()
		explorerShelves[player] = nil
	end
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if not plot or not data or sightCount(data) == 0 then
		return -- nothing to show until the first trophy
	end
	local base = plot.model.Base
	local origin = base.Position + Vector3.new(-base.Size.X / 2 - 6, base.Size.Y / 2, 13.5)
	local m = model("ExplorerShelf")
	local top = P(m, "Block", Vector3.new(2, 0.25, 8.4), origin + Vector3.new(0, 2.2, 0), rgb(120, 85, 55), Enum.Material.Wood)
	for _, z in { -3.8, 3.8 } do
		P(m, "Block", Vector3.new(1.8, 2.1, 0.3), origin + Vector3.new(0, 1.05, z), rgb(95, 65, 40), Enum.Material.Wood)
	end
	for i, sight in SIGHTS do
		if data.sights[sight.key] then
			MINI[sight.key](m, origin + Vector3.new(0, 2.33, (i - 2.5) * 2))
		end
	end
	sign(top, ("🧭 Explorer  %d / %d"):format(sightCount(data), #SIGHTS), rgb(255, 230, 150), 3, 24, 9)
	m.Parent = plot.model
	explorerShelves[player] = m
end

function WildsQuests.addPlayer(player)
	local ok, err = pcall(buildShelf, player)
	if not ok then
		warn("[WildsQuests] shelf failed:", err)
	end
end

-- Hooks from the Wilds -------------------------------------------------------------------
local function onTick(player, _run, root)
	local state = carry[player]
	if not state then
		state = { parts = 0, seen = {} }
		carry[player] = state
	end
	-- Sights: seen now, but the trophy only counts once they get home.
	local data = DataService.get(player)
	for _, sight in SIGHTS do
		local site = W.Sites[sight.key]
		if not state.seen[sight.key] and data and not (data.sights and data.sights[sight.key]) and (Vector3.new(site.X, root.Position.Y, site.Z) - root.Position).Magnitude < SEE_RANGE then
			state.seen[sight.key] = true
			notify(player, ("Discovered: %s! Get home alive to earn the trophy."):format(sight.name), rgb(255, 230, 150), true)
		end
	end
	-- The lost thing: first to touch it carries it.
	if lost and lost.model and not lost.holder and lost.spot and (lost.spot.position - root.Position).Magnitude < 6 then
		lost.holder = player
		clearLostSpot()
		showCarried(player, lost.def.item)
		notify(player, ("You found %s's %s! Carry it home!"):format(lost.def.who, lost.def.item), GOLD, true)
	end
	for i = #shipParts, 1, -1 do
		local entry = shipParts[i]
		if (entry.position - root.Position).Magnitude < 5.5 then
			table.remove(shipParts, i)
			local index = table.find(WildsService.extra, entry)
			if index then
				table.remove(WildsService.extra, index)
			end
			entry.model:Destroy()
			state.parts += 1
			notify(player, "Ship part found! Walk home to keep it.", rgb(120, 230, 255))
			task.delay(60, spawnShipPart, entry.kind)
		end
	end
end

local function onHome(player)
	local state = carry[player]
	carry[player] = nil
	if not state then
		return
	end
	if state.model then
		state.model:Destroy()
	end
	local data = DataService.get(player)
	if data and next(state.seen) then
		data.sights = data.sights or {}
		for _, sight in SIGHTS do
			if state.seen[sight.key] and not data.sights[sight.key] then
				data.sights[sight.key] = true
				notify(player, ("Explorer trophy: %s! You saw it and survived. (%d of %d)"):format(sight.name, sightCount(data), #SIGHTS), GOLD, true)
			end
		end
		WildsQuests.addPlayer(player) -- rebuilds the shelf
		onChanged(player)
	end
	if data and state.parts > 0 then
		data.ufoParts = math.min(W.ShipParts, (data.ufoParts or 0) + state.parts)
		local text = data.ufoParts >= W.ShipParts and "You have all the ship parts! Go fix the crashed UFO." or ("Ship parts safe: %d of %d."):format(data.ufoParts, W.ShipParts)
		notify(player, text, rgb(120, 230, 255), true)
		onChanged(player)
	end
	if lost and lost.holder == player then
		lostDelivered(player)
	end
end

-- The wolves won, or the carrier left: whatever they carried is dropped.
local function onDropped(player)
	local state = carry[player]
	carry[player] = nil
	if state and state.model then
		state.model:Destroy()
	end
	if lost and lost.holder == player then
		lost.holder = nil
		dropLostInWoods()
		if player.Parent then
			notify(player, ("You dropped %s's %s! It is back out in the woods."):format(lost.def.who, lost.def.item), rgb(255, 160, 120))
		end
	end
end

local function onWolf(player, wolf)
	local data = DataService.get(player)
	if not data then
		return
	end
	local state, quest = hermitState(data)
	if quest.kind == "wolf" and not state.done and state.progress < quest.need then
		state.progress += 1
		if state.progress == quest.need then
			notify(player, "Hermit's quest done! Visit his cabin for your reward.", rgb(230, 190, 130), true)
		end
	end
	if wolf.alpha then
		alphaRest[player] = os.clock() + W.Alpha.RestSeconds
		data.alphaWins = (data.alphaWins or 0) + 1
		if data.alphaWins == 1 then
			PetService.grantPet(player, "Wolf Pup")
			notify(player, "You beat the ALPHA WOLF! A Wolf Pup followed you home. It is yours!", GOLD, true)
		else
			data.coins += W.Alpha.Coins
			notify(player, ("You beat the ALPHA WOLF again! +%d Coins"):format(W.Alpha.Coins), GOLD, true)
		end
		onChanged(player)
	end
end

function WildsQuests.view(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	return { ufoParts = data.ufoParts or 0, alphaWins = data.alphaWins or 0, sights = sightCount(data) }
end

function WildsQuests.removePlayer(player)
	onDropped(player)
	alphaRest[player] = nil
	if explorerShelves[player] then
		explorerShelves[player]:Destroy()
		explorerShelves[player] = nil
	end
end

-- For the boot test: where the things to pick up are right now.
function WildsQuests.spots()
	local list = {}
	for _, entry in shipParts do
		table.insert(list, entry.position)
	end
	if lost and lost.spot then
		table.insert(list, lost.spot.position)
	end
	return list
end

-- For the boot test: builds every lost thing and ship part once.
function WildsQuests.selfTest()
	local built = 0
	for name in ITEMS do
		buildItem(name, CFrame.new(0, -200, 0)):Destroy()
		built += 1
	end
	for _, make in SHIP_PARTS do
		local m = model("Test")
		make(m)
		m:Destroy()
		built += 1
	end
	return built, lost ~= nil, #shipParts
end

function WildsQuests.start(deps, services)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	WildsService = services.WildsService
	PetService = services.PetService
	CosmeticsService = services.CosmeticsService
	GnomeService = services.GnomeService
	World = services.World
	PlotService = services.PlotService
	Mall = services.Mall
	LOST[1].at = Vector3.new(-13, 0, 0) -- Rancher Roy, middle of the plaza (see World.build)
	LOST[2].at = Mall.Defense
	LOST[3].at = Mall.Boutique

	folder = Instance.new("Folder")
	folder.Name = "WildsQuests"
	folder.Parent = workspace

	for name, build in { UFO = buildUfoSite, Cabin = buildCabin, Den = buildDen, Garden = buildGarden } do
		local ok, err = pcall(build)
		if not ok then
			warn("[WildsQuests] " .. name .. " failed to build:", err)
		end
	end
	for kind = 1, #SHIP_PARTS do
		spawnShipPart(kind)
	end
	WildsService.hooks.tick = onTick
	WildsService.hooks.home = onHome
	WildsService.hooks.defeat = onDropped
	WildsService.hooks.wolf = onWolf
	task.delay(45, loseNext)
end

return WildsQuests
