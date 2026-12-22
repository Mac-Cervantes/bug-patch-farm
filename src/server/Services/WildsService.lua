-- The Wilds: the forest ring around the gardens. Once a player owns a pet
-- they can head out there and pick up free seeds off the ground, with rarer
-- seeds further out. Wolves hunt anyone out there, and the longer a player
-- stays, the tougher the wolves get. Pets fight the wolves. If the wolves
-- win, the player respawns and cannot forage again for a while.
--
-- Seeds are carried until the player walks home. If the wolves win, the
-- player keeps the Common seeds and one better seed type from that run and
-- drops the rest. Pets, Coins, crops and banked seeds are never touched.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Seeds = require(ReplicatedStorage.Shared.Seeds)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local WildsService = {}

local DataService, onChanged, notify, PetService
local rng = Random.new()
local folder
local W = GameConfig.Wilds
local pickups = {} -- { part, seed, position }
local runs = {} -- [Player] = { time, wolves = {}, nextWolf, gui, label, humanoid, told }

local function flatDistance(position)
	return math.sqrt(position.X * position.X + position.Z * position.Z)
end

local function clock(seconds)
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

-- Seeds ----------------------------------------------------------------------
local function seedFor(distance, edge)
	-- 0 where the deep woods begin, 1 at the far edge. Near the gardens it
	-- is Common seeds only; the better ones are the furthest in.
	local deepStart = W.Inner + W.SeedDeep
	local depth = math.clamp((distance - deepStart) / (W.Outer - deepStart), 0, 1)
	local roll = edge and 1 or rng:NextNumber()
	local rarity = "Common"
	-- Free seeds are mostly cheap ones: a rare find should feel rare.
	if roll < 0.001 * depth then
		rarity = "Legendary"
	elseif roll < 0.015 * depth then
		rarity = "Epic"
	elseif roll < 0.03 + 0.09 * depth then
		rarity = "Rare"
	elseif roll < 0.3 + 0.3 * depth then
		rarity = "Uncommon"
	end
	local options = {}
	for _, name in Seeds.Order do
		if Seeds.ByName[name].rarity == rarity and not Seeds.ByName[name].wildOnly then
			table.insert(options, name)
		end
	end
	return options[rng:NextInteger(1, math.max(1, #options))] or Seeds.Order[1]
end

-- Seed bags and treasure marks keep apart, so gathering means moving
-- through the woods rather than scooping up a cluster.
local SPREAD = 22
local treasures = {} -- { part, position }

-- Other things lying in the woods (quest items) and fixed places (cabin,
-- den, crashed UFO) that finds must keep clear of. See WildsQuests.lua.
WildsService.extra = {} -- { { position = Vector3 } }
WildsService.hooks = {} -- tick(player, run, root, dt), home(player), defeat(player), wolf(player, wolf)

local function hook(name, ...)
	local f = WildsService.hooks[name]
	if f then
		local ok, err = pcall(f, ...)
		if not ok then
			warn("[Wilds] hook " .. name .. " failed:", err)
		end
	end
end

-- Tree trunks, bushes and rocks, handed over by Scenery once they stand:
-- { x, z, r }. Nothing may spawn inside one.
local solids = {}

local function insideSolid(position, room)
	for _, s in solids do
		if (s.x - position.X) ^ 2 + (s.z - position.Z) ^ 2 < (s.r + room) ^ 2 then
			return true
		end
	end
	return false
end

-- room: studs the thing being placed needs around its middle.
local function crowded(position, room)
	if insideSolid(position, room or 1.5) then
		return true
	end
	for _, site in W.Sites do
		if (Vector3.new(site.X, 0, site.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude < 24 then
			return true
		end
	end
	for _, other in WildsService.extra do
		if (Vector3.new(other.position.X, 0, other.position.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude < SPREAD then
			return true
		end
	end
	for _, other in pickups do
		if (Vector3.new(other.position.X, 0, other.position.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude < SPREAD then
			return true
		end
	end
	for _, other in treasures do
		if (Vector3.new(other.position.X, 0, other.position.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude < SPREAD then
			return true
		end
	end
	return false
end

-- A clear spot in the woods between two distances from the middle, with
-- `room` studs free of trees and rocks around it.
function WildsService.freeSpot(minR, maxR, y, room)
	local position
	for _ = 1, room and 400 or 40 do -- a big clearing takes more looking
		local angle = rng:NextNumber() * math.pi * 2
		local distance = rng:NextNumber(minR, maxR)
		position = Vector3.new(math.cos(angle) * distance, y or 1.2, math.sin(angle) * distance)
		if (position - Vector3.new(W.Pond.X, position.Y, W.Pond.Z)).Magnitude > 26 and not crowded(position, room) then
			break
		end
	end
	return position
end

local function spawnPickup()
	local position
	local edge = false
	for _ = 1, 40 do
		local angle = rng:NextNumber() * math.pi * 2
		-- Most seeds lie deep in the woods; one in five is near the edge.
		edge = rng:NextNumber() < 0.2
		local distance = edge and rng:NextNumber(W.Inner + 8, W.Inner + W.SeedDeep) or rng:NextNumber(W.Inner + W.SeedDeep, W.Outer - 4)
		position = Vector3.new(math.cos(angle) * distance, 1.2, math.sin(angle) * distance)
		if (position - Vector3.new(W.Pond.X, 1.2, W.Pond.Z)).Magnitude > 26 and not crowded(position) then -- out of the pond, away from other finds
			break
		end
	end
	local seedName = seedFor(flatDistance(position), edge)
	local info = Seeds.ByName[seedName]
	local color = Seeds.RarityColors[info.rarity] or Color3.new(1, 1, 1)
	-- A burlap sack tied at the neck, with a patch in the crop's colour.
	local burlap = Color3.fromRGB(190, 150, 95)
	local part = Instance.new("Part")
	part.Name = "WildSeed"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(2.4, 2.4, 2.4)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Material = Enum.Material.Fabric
	part.Color = burlap
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	local function bit(shape, size, offset, bitColor, material)
		local p = Instance.new("Part")
		if shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		elseif shape == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Size = size
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = material or Enum.Material.Fabric
		p.Color = bitColor
		p.CFrame = part.CFrame * offset
		p.Parent = part
		return p
	end
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	bit("Cyl", Vector3.new(0.5, 2.2, 2.2), CFrame.new(0, -0.95, 0) * upright, burlap) -- flat bottom so it sits on the ground
	bit("Cyl", Vector3.new(0.8, 1.2, 1.2), CFrame.new(0, 1.3, 0) * upright, burlap) -- gathered neck
	bit("Cyl", Vector3.new(0.22, 1.35, 1.35), CFrame.new(0, 1.15, 0) * upright, Color3.fromRGB(120, 85, 45)) -- rope tie
	bit("Cyl", Vector3.new(0.5, 1.6, 1.6), CFrame.new(0, 1.85, 0) * upright, burlap) -- open top flaring out
	bit("Cyl", Vector3.new(0.12, 1.3, 1.3), CFrame.new(0, 2.08, 0) * upright, info.color, Enum.Material.SmoothPlastic) -- seeds showing in the top
	bit("Cyl", Vector3.new(0.12, 1.2, 1.2), CFrame.new(0, 0.05, -1.17) * CFrame.Angles(0, math.pi / 2, 0), info.color, Enum.Material.SmoothPlastic) -- patch on the front
	bit("Cyl", Vector3.new(0.12, 1.2, 1.2), CFrame.new(0, 0.05, 1.17) * CFrame.Angles(0, math.pi / 2, 0), info.color, Enum.Material.SmoothPlastic) -- and the back
	if info.rarity ~= "Common" and info.rarity ~= "Uncommon" then
		local sparkles = Instance.new("Sparkles") -- a gentle twinkle on the rare ones
		sparkles.SparkleColor = color
		sparkles.Parent = part
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(7, 1.4)
	gui.StudsOffset = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 25
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = seedName .. " seeds"
	label.Parent = gui
	gui.Parent = part
	part.Parent = folder
	table.insert(pickups, { part = part, seed = seedName, position = position })
end

-- Buried treasure ------------------------------------------------------------
local function spawnTreasure()
	local position
	for _ = 1, 40 do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = rng:NextNumber(W.Inner + 14, W.Outer - 4) -- a little deeper in than the first seeds
		position = Vector3.new(math.cos(angle) * distance, 0.25, math.sin(angle) * distance)
		if (position - Vector3.new(W.Pond.X, 0.25, W.Pond.Z)).Magnitude > 26 and not crowded(position, 3.5) then
			break
		end
	end
	-- A big red X on the ground.
	local part = Instance.new("Part")
	part.Name = "TreasureX"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(230, 40, 40)
	part.Size = Vector3.new(7, 0.3, 1.2)
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(45), 0)
	local other = part:Clone()
	other.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(-45), 0)
	other.Parent = part
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5, 2)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.MaxDistance = 30
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 215, 0)
	label.TextStrokeTransparency = 0.2
	label.Text = "⛏️"
	label.Parent = gui
	gui.Parent = part
	part.Parent = folder
	table.insert(treasures, { part = part, position = position })
end

local function treasureSeed()
	local total = 0
	for _, entry in W.TreasureSeeds do
		total += entry[2]
	end
	local pick = rng:NextNumber() * total
	local rarity = W.TreasureSeeds[1][1]
	for _, entry in W.TreasureSeeds do
		pick -= entry[2]
		if pick <= 0 then
			rarity = entry[1]
			break
		end
	end
	local options = {}
	for _, name in Seeds.Order do
		if Seeds.ByName[name].rarity == rarity and not Seeds.ByName[name].wildOnly then
			table.insert(options, name)
		end
	end
	return options[rng:NextInteger(1, math.max(1, #options))] or Seeds.Order[1]
end

-- Wolves ---------------------------------------------------------------------
-- Grey, white and black: every pack has one of each.
local FURS = { Color3.fromRGB(125, 130, 140), Color3.fromRGB(238, 240, 246), Color3.fromRGB(32, 32, 38) }

local function buildWolf(level, furIndex)
	local scale = 1 + math.min(level - 1, 8) * 0.12
	local fur = FURS[(furIndex or rng:NextInteger(1, #FURS) - 1) % #FURS + 1]
	local root = Instance.new("Part")
	root.Name = "Wolf"
	root.Size = Vector3.new(1.6, 1.6, 3.6) * scale
	root.Color = fur
	root.Material = Enum.Material.SmoothPlastic
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CFrame = CFrame.new()
	local function bit(size, offset, color, shape, material)
		local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
		if shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		end
		p.Size = size * scale
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(offset * scale)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		p.Parent = root
		return p
	end
	local dark = fur:Lerp(Color3.new(0, 0, 0), 0.3) -- ears, legs, snout and tail a shade darker
	bit(Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 0.7, -2.2), fur, "Ball") -- head
	bit(Vector3.new(0.7, 0.6, 1.1), Vector3.new(0, 0.45, -3.1), dark) -- snout
	bit(Vector3.new(0.3, 0.25, 0.25), Vector3.new(0, 0.6, -3.65), Color3.fromRGB(20, 20, 20), "Ball") -- nose
	for _, side in { -1, 1 } do
		bit(Vector3.new(0.4, 0.8, 0.4), Vector3.new(side * 0.45, 1.6, -2.1), dark) -- ears
		bit(Vector3.new(0.28, 0.28, 0.28), Vector3.new(side * 0.4, 0.95, -2.85), Color3.fromRGB(255, 50, 40), "Ball", Enum.Material.Neon) -- angry eyes
		bit(Vector3.new(0.45, 1.5, 0.45), Vector3.new(side * 0.55, -1.4, -1.2), dark) -- front legs
		bit(Vector3.new(0.45, 1.5, 0.45), Vector3.new(side * 0.55, -1.4, 1.3), dark) -- back legs
		bit(Vector3.new(0.14, 0.3, 0.14), Vector3.new(side * 0.22, 0.12, -3.5), Color3.new(1, 1, 1)) -- fangs
	end
	bit(Vector3.new(0.5, 0.5, 1.8), Vector3.new(0, 0.6, 2.6), dark) -- tail

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(6, 1.3)
	gui.StudsOffset = Vector3.new(0, 3 * scale, 0)
	gui.MaxDistance = 35
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 90, 70)
	label.TextStrokeTransparency = 0
	label.Text = ("Wolf  Lv %d"):format(level)
	label.Size = UDim2.fromScale(1, 0.55)
	label.Parent = gui
	-- Health bar under the name.
	local back = Instance.new("Frame")
	back.Name = "Health"
	back.Size = UDim2.fromScale(0.8, 0.3)
	back.Position = UDim2.fromScale(0.1, 0.62)
	back.BackgroundColor3 = Color3.fromRGB(40, 10, 10)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(240, 50, 50)
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Size = UDim2.fromScale(6, 2.2)
	gui.Parent = root
	-- Sounds come from the wolf itself, so they get louder as it gets closer.
	local function sound(name, id, volume)
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = "rbxassetid://" .. id
		s.Volume = volume
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = 110
		s.Parent = root
		return s
	end
	-- Pro Sound Effects library on Roblox (creator 7462895450), looked up by name:
	sound("Howl", 9120790529, 1.2) -- Wolf Howl Two Versions 1
	sound("Growl", 9120788137, 0.9) -- Wolf Growl 3
	sound("Snarl", 9120790555, 1) -- Wolf Snarl 1
	return root, 2.15 * scale, fill -- root, height of its centre above the ground, health bar
end

local function zap(from, to, color)
	local distance = (to - from).Magnitude
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(0.25, 0.25, distance)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	beam.Parent = folder
	Debris:AddItem(beam, 0.15)
end

-- Moves a run's seeds into the player's inventory. After a defeat only the
-- Common seeds and one better seed type (the rarest one found) are kept.
local function bank(player, run, defeated)
	local data = DataService.get(player)
	-- Treasure Coins only count if they are carried home.
	if data and not defeated and (run.coins or 0) > 0 then
		data.coins += run.coins
		notify(player, ("Treasure banked: +%d Coins!"):format(run.coins), Color3.fromRGB(255, 215, 0), true)
		onChanged(player)
	end
	run.coins = 0
	if not data or not next(run.haul) then
		return 0, 0
	end
	local keepType, keepRank = nil, 1
	for name in run.haul do
		local rank = table.find(Seeds.Rarities, Seeds.ByName[name].rarity) or 1
		if rank > keepRank then
			keepType, keepRank = name, rank
		end
	end
	local kept, lost = 0, 0
	for name, amount in run.haul do
		if not defeated or Seeds.ByName[name].rarity == "Common" or name == keepType then
			data.seeds[name] = (data.seeds[name] or 0) + amount
			kept += amount
		else
			lost += amount
		end
	end
	run.haul = {}
	onChanged(player)
	return kept, lost
end

local function endRun(player)
	local run = runs[player]
	if not run then
		return
	end
	runs[player] = nil
	bank(player, run, false) -- anything still carried (for example on leaving the game) is kept
	for _, wolf in run.wolves do
		wolf.part:Destroy()
	end
	if run.gui then
		run.gui:Destroy()
	end
end

-- The wolves won: drop most of the haul, start the cooldown, send them home.
local function defeat(player, run, data, humanoid)
	data.forageUntil = os.time() + W.Cooldown
	hook("defeat", player)
	local kept, lost = bank(player, run, true)
	notify(player, ("The wolves got you! Kept %d seeds, dropped %d. Forage again in %s."):format(kept, lost, clock(W.Cooldown)), Color3.fromRGB(255, 110, 90), true)
	endRun(player)
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
	end
end

local function level(run)
	return 1 + math.floor(run.time / W.LevelEvery)
end

local function meter(player, run, root)
	if not run.gui or run.gui.Parent ~= root then
		local gui = Instance.new("BillboardGui")
		gui.Name = "WildsMeter"
		gui.Size = UDim2.fromScale(9, 1.5)
		gui.StudsOffset = Vector3.new(0, 4.6, 0)
		gui.MaxDistance = 40
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Parent = gui
		gui.Parent = root
		run.gui, run.label = gui, label
	end
end

local function tick(dt)
	local now = os.time()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local data = DataService.get(player)
		local run = runs[player]
		if not root or not humanoid or not data then
			endRun(player)
			continue
		end
		-- The wolves won: back home, and no foraging for a while.
		if run and (humanoid ~= run.humanoid or humanoid.Health <= 0) then
			if run.hunted then
				defeat(player, run, data, nil)
			else
				hook("defeat", player) -- anything carried is dropped
				endRun(player)
			end
			continue
		end
		-- Caught by a wolf: a teammate who reaches them in time saves them
		-- and their whole haul.
		if run and run.caughtAt then
			local left = W.RescueSeconds - (os.clock() - run.caughtAt)
			local rescuer = nil
			for _, other in Players:GetPlayers() do
				local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				if other ~= player and other.Team ~= nil and other.Team == player.Team and otherRoot and (otherRoot.Position - root.Position).Magnitude <= W.RescueRange then
					rescuer = other
				end
			end
			if rescuer then
				run.caughtAt = nil
				for _, wolf in run.wolves do
					wolf.part:Destroy()
				end
				run.wolves = {}
				run.nextWolf = run.time + W.WolfEvery
				humanoid.Health = math.max(humanoid.Health, humanoid.MaxHealth * 0.5)
				PetService.refreshSpeed(player)
				notify(player, ("%s rescued you! Run home with your seeds!"):format(rescuer.DisplayName), Color3.fromRGB(120, 255, 140), true)
				notify(rescuer, ("You rescued %s!"):format(player.DisplayName), Color3.fromRGB(120, 255, 140), true)
				if WildsService.onHelp then
					task.spawn(WildsService.onHelp, player, rescuer, "rescued you")
				end
			elseif left <= 0 then
				defeat(player, run, data, humanoid)
			elseif run.label then
				run.label.Text = ("HELP!  %d"):format(math.ceil(left))
				run.label.TextColor3 = Color3.fromRGB(255, 60, 60)
			end
			continue
		end
		local distance = flatDistance(root.Position)
		local inWilds = distance > W.Inner and humanoid.Health > 0
		if not inWilds then
			if run then
				local kept = bank(player, run, false)
				if kept > 0 then
					notify(player, ("Safe! You brought home %d seeds."):format(kept), Color3.fromRGB(120, 255, 140), true)
				end
				hook("home", player)
				endRun(player)
			end
			continue
		end
		if not run then
			run = { time = 0, wolves = {}, nextWolf = W.FirstWolf, humanoid = humanoid, hunted = false, haul = {}, carried = 0 }
			runs[player] = run
		end
		meter(player, run, root)
		local hasPet = data.pets and #data.pets > 0
		local resting = (data.forageUntil or 0) > now
		if not hasPet then
			run.label.Text = "Get a pet to forage here"
			run.label.TextColor3 = Color3.fromRGB(255, 220, 120)
			continue
		end
		if resting then
			run.label.Text = "Forage again in " .. clock(data.forageUntil - now)
			run.label.TextColor3 = Color3.fromRGB(255, 160, 120)
			continue
		end
		if not run.told then
			run.told = true
			notify(player, "THE WILDS! Grab glowing seeds, then walk home to keep them. Wolves get tougher the longer you stay.", Color3.fromRGB(255, 200, 90), true)
		end
		-- Safe places (campfires, the lookout tree): the danger stops rising
		-- there and wolves keep back, but it never goes down.
		run.safe = WildsService.safeCheck ~= nil and WildsService.safeCheck(player, root) == true
		if not run.safe then
			run.time += dt
		end
		local danger = level(run)
		hook("tick", player, run, root, dt)
		run.label.Text = run.safe and ("🔥 Safe here   Seeds %d"):format(run.carried) or ("Danger %d   Seeds %d"):format(danger, run.carried)
		run.label.TextColor3 = Color3.fromRGB(120, 255, 140):Lerp(Color3.fromRGB(255, 50, 50), math.min(danger - 1, 6) / 6)

		-- Dig up treasure by staying on an X. Each player has their own
		-- progress; whoever finishes first gets it.
		local onSpot = nil
		for _, spot in treasures do
			if (spot.position - root.Position).Magnitude < W.DigRange then
				onSpot = spot
				break
			end
		end
		if onSpot then
			if run.digSpot ~= onSpot then
				run.digSpot, run.dug = onSpot, 0
			end
			run.dug += dt
			run.label.Text = ("⛏️ Digging %d%%"):format(math.min(100, run.dug / W.DigSeconds * 100))
			run.label.TextColor3 = Color3.fromRGB(255, 215, 0)
			if run.dug >= W.DigSeconds then
				local index = table.find(treasures, onSpot)
				if index then
					table.remove(treasures, index)
					onSpot.part:Destroy()
					task.delay(W.TreasureRespawn, spawnTreasure)
					local coins = math.floor(W.TreasureCoins * danger * rng:NextNumber(1, 2))
					local seedName = treasureSeed()
					run.coins = (run.coins or 0) + coins
					run.haul[seedName] = (run.haul[seedName] or 0) + 1
					run.carried += 1
					notify(player, ("TREASURE! %d Coins and a %s seed. Walk home to keep them!"):format(coins, seedName), Color3.fromRGB(255, 215, 0), true)
				end
				run.digSpot, run.dug = nil, 0
			end
		else
			run.digSpot, run.dug = nil, 0
		end

		-- Pick up seeds by walking into them.
		for i = #pickups, 1, -1 do
			local pickup = pickups[i]
			if (pickup.position - root.Position).Magnitude < 5 then
				table.remove(pickups, i)
				pickup.part:Destroy()
				-- Carried, not banked: it only counts once you walk home.
				run.haul[pickup.seed] = (run.haul[pickup.seed] or 0) + 1
				run.carried += 1
				local info = Seeds.ByName[pickup.seed]
				notify(player, ("Found a %s seed! Walk home to keep it."):format(pickup.seed), Seeds.RarityColors[info.rarity])
				task.delay(W.SeedRespawn, spawnPickup)
			end
		end

		-- Wolves hunt as a pack of three, as tough as the danger level. A new
		-- pack comes a while after the last one is beaten.
		if #run.wolves > 0 then
			run.nextWolf = math.max(run.nextWolf, run.time + W.WolfEvery)
		elseif run.time >= run.nextWolf and not run.safe then
			run.nextWolf = run.time + W.WolfEvery
			local first = rng:NextNumber() * math.pi * 2
			for n = 1, W.PackSize do
				local ok, part, height, fill = pcall(buildWolf, danger, n)
				if ok then
					-- Each wolf has its own place in the ring around the player.
					local slot = first + (n - 1) / W.PackSize * math.pi * 2
					local start = root.Position + Vector3.new(math.cos(slot) * 45, 0, math.sin(slot) * 45)
					part.Parent = folder
					part.CFrame = CFrame.new(start.X, height, start.Z)
					table.insert(run.wolves, { part = part, height = height, hp = W.WolfHp * danger, maxHp = W.WolfHp * danger, fill = fill, level = danger, biteAt = 0, slot = slot, stride = rng:NextNumber() * 6, growlAt = os.clock() + 2 + n })
					if n == 1 then
						part.Howl:Play() -- the pack leader howls as the hunt begins
					end
					run.hunted = true
				end
			end
			run.lunger, run.lungeAt = 1, os.clock() + W.LungeSeconds
			notify(player, "AWOOO! A wolf pack has your scent! Fight or run home!", Color3.fromRGB(255, 110, 90), true)
		end
		-- The pack takes turns: one wolf lunges in while the others circle.
		if #run.wolves > 0 and os.clock() >= (run.lungeAt or 0) then
			run.lunger = (run.lunger or 0) % #run.wolves + 1
			run.lungeAt = os.clock() + W.LungeSeconds
		end
		run.circle = (run.circle or 0) + dt * 0.5 -- the ring slowly turns around the player

		-- Wolves chase and bite. They will not follow anyone out of the Wilds.
		for i = #run.wolves, 1, -1 do
			local wolf = run.wolves[i]
			local position = wolf.part.Position
			local lunging = not run.safe and i == math.clamp(run.lunger or 1, 1, #run.wolves)
			local goal = Vector3.new(root.Position.X, wolf.height, root.Position.Z)
			if not lunging then
				-- Hold its place in the ring, cutting off the way out.
				local a = wolf.slot + run.circle
				local ring = run.safe and W.SafeRing or W.PackRing -- they wait outside a safe place
				goal += Vector3.new(math.cos(a) * ring, 0, math.sin(a) * ring)
			end
			local offset = goal - position
			local speed = wolf.speed or math.min(W.WolfSpeed + wolf.level * W.WolfSpeedPerLevel, W.WolfSpeedMax)
			-- Only the flat distance counts: the wolf's body bounds up and down.
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if os.clock() >= wolf.growlAt and flat.Magnitude < 30 then
				wolf.growlAt = os.clock() + 4 + rng:NextNumber() * 3
				wolf.part.Growl:Play()
			end
			if flat.Magnitude > (lunging and 3.5 or 1.5) then
				-- A bounding run: paws push off the ground, the body rocks
				-- nose-up on the way up and nose-down on the way down.
				wolf.stride += dt * (6 + speed * 0.35)
				local hop = math.abs(math.sin(wolf.stride))
				local ground = Vector3.new(position.X, 0, position.Z) + flat.Unit * math.min(flat.Magnitude, speed * dt)
				local body = Vector3.new(ground.X, wolf.height + hop * 0.9, ground.Z)
				wolf.part.CFrame = CFrame.lookAt(body, Vector3.new(goal.X, body.Y, goal.Z)) * CFrame.Angles(math.cos(wolf.stride) * math.sin(wolf.stride) * 0.5, 0, 0)
			elseif not lunging then
				-- In its place in the ring: stand and stare at the player.
				local me = Vector3.new(position.X, wolf.height, position.Z)
				local them = Vector3.new(root.Position.X, wolf.height, root.Position.Z)
				if (them - me).Magnitude > 0.5 then
					wolf.part.CFrame = CFrame.lookAt(me, them)
				end
			elseif os.clock() >= wolf.biteAt then
				wolf.biteAt = os.clock() + 1
				wolf.part.Snarl:Play()
				-- Feet back on the ground, lunging at the player.
				wolf.part.CFrame = CFrame.lookAt(Vector3.new(position.X, wolf.height, position.Z), goal)
				local bite = wolf.bite or (W.WolfBite + wolf.level * W.WolfBitePerLevel)
				if humanoid.Health - bite > 1 then
					humanoid:TakeDamage(bite)
				elseif player.Team then
					-- Down, but a teammate can still save them.
					humanoid.Health = 1
					humanoid.WalkSpeed = 0
					run.caughtAt = os.clock()
					notify(player, "A wolf caught you! A teammate can rescue you.", Color3.fromRGB(255, 110, 90), true)
					for _, other in Players:GetPlayers() do
						if other ~= player and other.Team == player.Team then
							notify(other, ("%s is caught in the Wilds! Run to them in %d seconds!"):format(player.DisplayName, W.RescueSeconds), Color3.fromRGB(255, 110, 90), true)
						end
					end
					break
				else
					defeat(player, run, data, humanoid)
					break
				end
			end
		end
	end
	for player in runs do
		if not player.Parent then
			endRun(player)
		end
	end
end

-- Pets fight the wolves hunting their owner.
local function fightTick()
	for player, run in runs do
		if #run.wolves == 0 then
			continue
		end
		for _, fighter in PetService.getFighters(player) do
			local target, best = nil, 22 -- same as Bugs.PetRange: wolves must be close for pets to hit
			for _, wolf in run.wolves do
				local d = (wolf.part.Position - fighter.part.Position).Magnitude
				if d < best then
					target, best = wolf, d
				end
			end
			if target then
				zap(fighter.part.Position, target.part.Position, Color3.new(1, 1, 1))
				target.hp -= fighter.damage * 0.5
				if target.fill then
					target.fill.Size = UDim2.fromScale(math.clamp(target.hp / target.maxHp, 0, 1), 1)
				end
				if target.hp <= 0 then
					table.remove(run.wolves, table.find(run.wolves, target))
					target.part:Destroy()
					local data = DataService.get(player)
					hook("wolf", player, target)
					if data and not target.alpha then
						local coins = W.WolfCoins * target.level
						data.coins += coins
						notify(player, ("Your pets beat a Lv %d wolf! +%d Coins"):format(target.level, coins), Color3.fromRGB(255, 215, 0))
						onChanged(player)
					end
				end
			end
		end
	end
end

-- The Alpha Wolf from the den: one huge wolf that joins the player's hunt.
-- Returns false and a reason if it cannot come out right now.
function WildsService.spawnAlpha(player, from)
	local run = runs[player]
	local data = DataService.get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not run or not data or not root or not run.told or (data.forageUntil or 0) > os.time() then
		return false, "You need a pet with you, and to be rested, to face the Alpha."
	end
	for _, wolf in run.wolves do
		if wolf.alpha then
			return false, "The Alpha is already after you!"
		end
	end
	local A = W.Alpha
	local part, height, fill = buildWolf(9, 3) -- the biggest size, black fur
	local gui = part:FindFirstChildOfClass("BillboardGui")
	local label = gui and gui:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = "ALPHA WOLF"
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 60, 40)
	glow.Range = 14
	glow.Parent = part
	part.Parent = folder
	part.CFrame = CFrame.new(from.X, height, from.Z)
	table.insert(run.wolves, 1, { part = part, height = height, hp = A.Hp, maxHp = A.Hp, fill = fill, level = 1, alpha = true, bite = A.Bite, speed = A.Speed, biteAt = 0, slot = 0, stride = 0, growlAt = os.clock() + 2 })
	run.lunger, run.lungeAt = 1, os.clock() + W.LungeSeconds
	run.hunted = true
	part.Howl:Play()
	return true
end

function WildsService.removePlayer(player)
	endRun(player)
end

-- The trees and rocks are built after the first seeds are out: keep clear of
-- them from now on, and move anything that ended up inside one.
function WildsService.keepClearOf(list)
	solids = list
	for _, group in { { list = pickups, spawn = spawnPickup, room = 1.5 }, { list = treasures, spawn = spawnTreasure, room = 3.5 } } do
		for i = #group.list, 1, -1 do
			local entry = group.list[i]
			if insideSolid(entry.position, group.room) then
				table.remove(group.list, i)
				entry.part:Destroy()
				group.spawn()
			end
		end
	end
end

function WildsService.start(deps, petService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PetService = petService

	folder = Instance.new("Folder")
	folder.Name = "Wilds"
	folder.Parent = workspace
	for _ = 1, W.Seeds do
		spawnPickup()
	end
	for _ = 1, W.Treasures do
		spawnTreasure()
	end

	local sinceFight = 0
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(tick, dt)
		if not ok then
			warn("[Wilds] tick failed:", err)
		end
		sinceFight += dt
		if sinceFight >= 0.5 then
			sinceFight = 0
			local fine, problem = pcall(fightTick)
			if not fine then
				warn("[Wilds] fight failed:", problem)
			end
		end
	end)
end

return WildsService
