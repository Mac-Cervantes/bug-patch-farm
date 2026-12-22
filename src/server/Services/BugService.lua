-- Swarm bugs: the first-time invasion, weekend waves, pet combat with
-- Powers, swatting, and the Meteor Shower.
--
-- Fair-play rules enforced here:
--   * Opening-invasion bugs never eat anything. A new player cannot lose.
--   * A swarm eats at most half of a garden's plants (or 3, if that is more)
--     and never touches Legendary or Mythic plants.
--   * Swarm bugs bite players, but a knocked-out player loses nothing: they
--     respawn at their garden with a few seconds of safety.
--   * Bugs only attack plots whose owner is online.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MarketplaceService = game:GetService("MarketplaceService")

local Bugs = require(ReplicatedStorage.Shared.Bugs)
local Products = require(ReplicatedStorage.Shared.Products)
local AttackerModels = require(ReplicatedStorage.Shared.AttackerModels)
local Powers = require(ReplicatedStorage.Shared.Powers)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local BugService = {}

local rng = Random.new()
local DataService, PlotService, PetService, onChanged, notify, announce, track
local folder

-- [Player] = { bugs = {}, tutorial = bool, eaten = n, shells = n, paused = bool,
--              startedAt = t, spawning = bool }
local waves = {}
local nextWaveAt = 0
local attackCount = 0
local lastAttacked = {} -- [Player] = os.clock() of their last wave, for taking turns
local nextTheme = Bugs.Themes[1] -- what the next attack will be (shown on the countdown)
-- The two server robots (see Bugs.lua). Built in BugService.start.
local guardian = { pot = 0, untilTime = 0, donors = {} }
local personal = { owner = nil, untilTime = 0 }
local GUARDIAN_SPOT = Vector3.new(-28, 0.2, 32)
local PERSONAL_SPOT = Vector3.new(28, 0.2, 32)

local function coinText(n)
	if n >= 1e6 then
		return ("%gM"):format(n / 1e6)
	elseif n >= 1e3 then
		return ("%gK"):format(n / 1e3)
	end
	return tostring(n)
end

local function clock(seconds)
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local releasePersonal -- defined with the robots below

local function plotCenter(player)
	local plot = PlotService.getPlot(player)
	return plot and plot.model.Base.Position
end

local function randomPointOnPlot(player)
	local plot = PlotService.getPlot(player)
	local base = plot.model.Base
	return base.Position + Vector3.new((rng:NextNumber() - 0.5) * base.Size.X * 0.8, 1.5, (rng:NextNumber() - 0.5) * base.Size.Z * 0.8)
end

-- The living player closest to `position` who is in or near this garden.
-- Players out foraging in the Wilds are left to the wolves.
local function findPrey(owner, position)
	local center = plotCenter(owner)
	local best, bestDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if center and root and humanoid and humanoid.Health > 0 then
			local spot = Vector3.new(root.Position.X, 0, root.Position.Z)
			local home = (spot - Vector3.new(center.X, 0, center.Z)).Magnitude
			local distance = (spot - Vector3.new(position.X, 0, position.Z)).Magnitude
			if home <= Bugs.HuntRange and spot.Magnitude < GameConfig.Wilds.Inner and distance < bestDistance then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

-- Bugs go for the plants. Hunters, and everyone once there is nothing left
-- they may eat, go for the players instead.
local function pickTarget(player, wave, bug)
	bug.targetTile = nil
	bug.eating = 0
	bug.hunting = false
	if not wave.tutorial and bug.info.hunter then
		local prey = findPrey(player, bug.part.Position)
		if prey then
			bug.hunting = true
			bug.target = prey.Position
			return
		end
	end
	if not wave.tutorial and wave.eaten < wave.eatLimit then
		local options = {}
		for _, tile in PlotService.plantedTiles(player) do
			if not Bugs.SafeRarities[tile.rarity] then
				table.insert(options, tile)
			end
		end
		if #options > 0 then
			local tile = options[rng:NextInteger(1, #options)]
			bug.targetTile = tile.index
			bug.target = tile.position + Vector3.new(0, 1.5, 0)
			return
		end
	end
	if not wave.tutorial then
		local prey = findPrey(player, bug.part.Position)
		if prey then
			bug.hunting = true
			bug.target = prey.Position
			return
		end
	end
	bug.target = randomPointOnPlot(player)
end

-- A pulsing red ring around a garden that is under attack.
local function makeRing(player)
	local plot = PlotService.getPlot(player)
	if not plot then
		return nil
	end
	local base = plot.model.Base
	local diameter = math.sqrt(base.Size.X ^ 2 + base.Size.Z ^ 2) + 8
	local ring = Instance.new("Part")
	ring.Name = "AttackRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, diameter, diameter)
	ring.CFrame = CFrame.new(base.Position.X, 0.25, base.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 30, 30)
	ring.Transparency = 0.2
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 40, 40)
	light.Range = 60
	light.Brightness = 3
	light.Parent = ring
	ring.Parent = folder
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.75 }):Play()
	return ring
end

local function endWave(player, message)
	local wave = waves[player]
	if not wave then
		return
	end
	if wave.ring then
		wave.ring:Destroy()
	end
	PlotService.setAttacked(player, false)
	for _, bug in wave.bugs do
		bug.part:Destroy()
	end
	waves[player] = nil
	if BugService.onHelp and not wave.tutorial then
		for helper in wave.helpers do
			task.spawn(BugService.onHelp, player, helper, "defended your garden")
		end
	end
	if not wave.tutorial and wave.eaten == 0 and wave.shells > 0 then
		local data = DataService.get(player)
		if data then
			data.bugShells = (data.bugShells or 0) + Bugs.PerfectBonus
			notify(player, ("Perfect defense! No plants eaten. +%d bonus Bug Shells."):format(Bugs.PerfectBonus), Color3.fromRGB(255, 215, 0))
		end
	end
	local names = {}
	for helper, kills in wave.helpers do
		if helper.Parent then
			table.insert(names, helper.DisplayName)
			local helperData = DataService.get(helper)
			if helperData then
				helperData.coins += Bugs.HelpReward
				onChanged(helper)
			end
			notify(helper, ("You helped defend %s's garden! %d bugs squashed, +%d Coins."):format(player.DisplayName, kills, Bugs.HelpReward), Color3.fromRGB(150, 255, 150))
		end
	end
	if #names > 0 then
		notify(player, "Thanks to your helpers: " .. table.concat(names, ", "), Color3.fromRGB(150, 220, 255))
	end
	if message then
		notify(player, message, Color3.fromRGB(150, 255, 150))
	end
	onChanged(player)
end

local function finishTutorial(player, usedMeteor)
	local data = DataService.get(player)
	if data and not data.tutorialDone then
		data.tutorialDone = true
		player:SetAttribute("Opening", nil) -- the menus appear (Menus.client.lua)
		data.coins += Bugs.TutorialReward
	end
	endWave(player, usedMeteor and ("Garden saved! +%d Coins. Now plant your Carrots and get growing."):format(Bugs.TutorialReward)
		or ("The bugs gave up. +%d Coins. Your Meteor Shower is saved for later."):format(Bugs.TutorialReward))
end

-- `by` is whoever landed the kill. A helper earns the Bug Shells too, and
-- the garden's owner still gets theirs, so helping never costs anyone.
local function killBug(player, wave, bug, by)
	local index = table.find(wave.bugs, bug)
	if not index then
		return
	end
	table.remove(wave.bugs, index)
	bug.part:Destroy()
	local credit = (by and by.Parent) and by or player
	if not wave.tutorial then
		track(credit, "bugs", 1)
		if BugService.onDefeat and bug.kind then
			-- Trophy jars: whoever landed the last hit may catch it.
			local look = wave.theme.looks[bug.kind]
			task.spawn(BugService.onDefeat, credit, wave.theme.name, bug.kind, look and look.name or bug.kind)
		end
	end
	if not wave.tutorial then
		local data = DataService.get(player)
		if data then
			local shells = bug.info.shells * (wave.mult or 1)
			data.bugShells = (data.bugShells or 0) + shells
			wave.shells += shells
		end
	end
	if by and by ~= player and by.Parent then
		wave.helpers[by] = (wave.helpers[by] or 0) + 1
		local helperData = DataService.get(by)
		if helperData and not wave.tutorial then
			helperData.bugShells = (helperData.bugShells or 0) + bug.info.shells * (wave.mult or 1)
			onChanged(by)
		end
	end
	if #wave.bugs == 0 and not wave.spawning then
		if wave.tutorial then
			finishTutorial(player, false)
		else
			endWave(player, ("%s defeated! You earned %d Bug Shells."):format(wave.theme.name, wave.shells))
			if BugService.onWin then
				task.spawn(BugService.onWin, player)
			end
		end
	else
		onChanged(player)
	end
end

local function damage(player, wave, bug, amount, by)
	bug.hp -= amount
	if bug.hp <= 0 then
		killBug(player, wave, bug, by)
	else
		bug.part.Transparency = 0.35
		task.delay(0.1, function()
			if bug.part.Parent then
				bug.part.Transparency = 0
			end
		end)
	end
end

-- Small unanchored decoration welded to an attacker, so it follows along.
local function decorate(body, size, offset, color, shape, material)
	local d = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	if shape == "Ball" then
		d.Shape = Enum.PartType.Ball
	end
	d.Size = size
	d.Color = color
	d.Material = material or Enum.Material.SmoothPlastic
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	d.Massless = true
	d.CFrame = CFrame.new(body.Position + offset)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = d
	weld.Parent = d
	d.Parent = body
	return d
end

local function spawnBug(player, wave, kind)
	local info = Bugs.Types[kind]
	local look = (wave.theme or Bugs.Themes[1]).looks[kind]
	local center = plotCenter(player)
	if not center then
		return
	end
	-- Attackers come out of the Wilds: from the forest on the far side of the
	-- garden, never from the plaza.
	local outward = math.atan2(center.Z, center.X)
	local angle = outward + (rng:NextNumber() - 0.5) * math.rad(100)
	local distance = GameConfig.Wilds.Inner + rng:NextNumber(6, 22)
	local height = info.flying and 7 or 1.5
	local size = info.size
	local start = Vector3.new(math.cos(angle) * distance, height, math.sin(angle) * distance)
	if wave.tutorial then
		-- The opening attack starts close by, on the side a new player faces (-Z).
		local side = math.rad(-90) + (rng:NextNumber() - 0.5) * math.rad(110)
		start = Vector3.new(center.X + math.cos(side) * Bugs.TutorialDistance, height, center.Z + math.sin(side) * Bugs.TutorialDistance)
	end
	-- A proper little model for each theme (see AttackerModels); a plain ball if that fails.
	local built, part, faceOffset, faceSize = pcall(AttackerModels.build, (wave.theme or Bugs.Themes[1]).name, kind, look, size)
	if not built or typeof(part) ~= "Instance" then
		part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(size, size, size)
		part.Color = look.color
		part.Material = Enum.Material.SmoothPlastic
		faceOffset, faceSize = nil, nil
	end
	part.Name = look.name
	part.Anchored = true
	part.CanCollide = false
	-- Angry face (always turned toward the camera).
	local face = Instance.new("BillboardGui")
	face.Name = "Face"
	local faceWidth = typeof(faceSize) == "number" and faceSize or size
	face.Size = UDim2.fromScale(faceWidth, faceWidth)
	if typeof(faceOffset) == "Vector3" then
		face.StudsOffset = faceOffset -- on the head
	end
	face.AlwaysOnTop = false
	face.MaxDistance = 150
	local function bit(size, position, color, rotation, round)
		local f = Instance.new("Frame")
		f.Size = size
		f.Position = position
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.Rotation = rotation or 0
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		f.Parent = face
	end
	local white, black, red = Color3.new(1, 1, 1), Color3.new(0, 0, 0), Color3.fromRGB(200, 20, 20)
	bit(UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.3, 0.45), white, 0, true) -- eyes
	bit(UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.7, 0.45), white, 0, true)
	bit(UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.33, 0.48), black, 0, true) -- pupils
	bit(UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.67, 0.48), black, 0, true)
	bit(UDim2.fromScale(0.34, 0.08), UDim2.fromScale(0.3, 0.28), black, 25) -- angry brows
	bit(UDim2.fromScale(0.34, 0.08), UDim2.fromScale(0.7, 0.28), black, -25)
	bit(UDim2.fromScale(0.36, 0.1), UDim2.fromScale(0.5, 0.75), red, 0, true) -- snarl
	bit(UDim2.fromScale(0.07, 0.1), UDim2.fromScale(0.42, 0.72), white, 0) -- fangs
	bit(UDim2.fromScale(0.07, 0.1), UDim2.fromScale(0.58, 0.72), white, 0)
	face.Parent = part

	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = Bugs.TapRange
	click.Parent = part
	CollectionService:AddTag(part, "Attacker") -- the blaster crosshair locks onto these
	part.Parent = folder
	-- Placed after parenting so the welded pieces come along. Faces the garden.
	part.CFrame = CFrame.lookAt(start, Vector3.new(center.X, start.Y, center.Z))

	if BugService.isNight and BugService.isNight() then
		-- Night attackers glow an eerie red.
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 40, 40)
		glow.Brightness = 3
		glow.Range = 10
		glow.Parent = part
		local outline = Instance.new("Highlight")
		outline.FillTransparency = 1
		outline.OutlineColor = Color3.fromRGB(255, 60, 60)
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.Parent = part
	end

	local bug = {
		kind = kind,
		part = part,
		material = part.Material,
		info = info,
		hp = info.hp * (wave.tutorial and 1 or Bugs.WaveHpScale * wave.tough),
		speed = info.speed * (wave.tutorial and 1 or Bugs.WaveSpeedScale),
		height = height,
		slowUntil = 0,
		slowFactor = 1,
		frozenUntil = 0,
		dotUntil = 0,
		dot = 0,
		eating = 0,
	}
	pickTarget(player, wave, bug)
	table.insert(wave.bugs, bug)
	-- Anyone can swat bugs, so friends can help defend.
	click.MouseClick:Connect(function(clicker)
		if waves[player] == wave then
			damage(player, wave, bug, Bugs.ClickDamage, clicker)
		end
	end)
end

local function startWave(player, tutorial, theme)
	if waves[player] or not PlotService.getPlot(player) then
		return nil
	end
	local wave = { theme = theme or Bugs.Themes[1], bugs = {}, tutorial = tutorial, eaten = 0, shells = 0, paused = false, startedAt = os.clock(), spawning = false, helpers = {}, tough = 1, bite = 1, eatLimit = 0 }
	wave.ring = makeRing(player)
	PlotService.setAttacked(player, true)
	waves[player] = wave
	return wave
end

-- Opening invasion ---------------------------------------------------------
function BugService.startTutorial(player)
	local data = DataService.get(player)
	if not data or data.tutorialDone then
		return
	end
	-- First let them plant and pick one crop. A player who only looks around
	-- still gets the bugs after a while, so something always happens.
	local joined = os.clock()
	while player.Parent and data.stats.harvested == 0 and os.clock() - joined < Bugs.TutorialMaxWait do
		task.wait(0.5)
	end
	task.wait(Bugs.TutorialAfterHarvest)
	if not player.Parent or data.tutorialDone then
		return
	end
	local wave = startWave(player, true)
	if not wave then
		return
	end
	data.meteors = math.max(data.meteors or 0, 1) -- the free one
	wave.spawning = true
	notify(player, "Bugs are invading your garden!", Color3.fromRGB(255, 90, 90), true)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			notify(other, ("%s's garden is being invaded! Run over and help squash bugs."):format(player.DisplayName), Color3.fromRGB(255, 200, 60))
		end
	end
	onChanged(player)
	task.delay(4, function()
		if waves[player] == wave then
			notify(player, "You're being overrun! Use your FREE Meteor Shower!", Color3.fromRGB(255, 200, 60), true)
		end
	end)
	task.spawn(function()
		while waves[player] == wave and wave.spawning do
			if #wave.bugs < Bugs.TutorialMaxBugs and not wave.paused then
				for i = 1, Bugs.TutorialSpawnCount do
					spawnBug(player, wave, i == 1 and "Beetle" or "Aphid")
				end
				onChanged(player)
			end
			if os.clock() - wave.startedAt > Bugs.TutorialAutoRescue then
				wave.spawning = false
				finishTutorial(player, false)
				return
			end
			task.wait(Bugs.TutorialSpawnEvery)
		end
	end)
end

-- Weekend waves ------------------------------------------------------------
local function startWeekendWave(player, scale, mega, theme)
	local data = DataService.get(player)
	if not data or not data.tutorialDone then
		return
	end
	local wave = startWave(player, false, theme)
	if not wave then
		return
	end
	-- Swarms grow with the owner's level, so better pets and blasters are
	-- needed but a new player's first raids stay beatable.
	wave.tough = 1 + Bugs.HpPerLevel * (math.min(data.level or 1, Bugs.HpLevelCap) - 1)
	wave.bite = math.min(1, Bugs.BiteStart + Bugs.BitePerLevel * ((data.level or 1) - 1))
	wave.eatLimit = math.max(Bugs.MinEatLimit, math.floor(#PlotService.plantedTiles(player) * Bugs.EatShare))
	for kind, count in Bugs.Wave do
		for _ = 1, math.ceil(count * (scale or 1)) do
			spawnBug(player, wave, kind)
		end
	end
	wave.mult = mega and Bugs.MegaShellMultiplier or 1
	local title = wave.theme.title
	notify(player, ((mega and "MEGA " or "") .. "%s! %s are attacking your garden! Get close, tap them and your pets fight!"):format(title, wave.theme.name), Color3.fromRGB(255, 90, 90), true)
	if guardian.untilTime > os.time() then
		notify(player, "The Guardian Robot is defending your garden!", Color3.fromRGB(90, 220, 255))
	elseif personal.owner ~= player then
		notify(player, ("Too busy to fight? Donate to the Guardian Robot at the plaza (%s / %s Coins)."):format(coinText(guardian.pot), coinText(Bugs.GuardianGoal)), Color3.fromRGB(150, 220, 255))
	end
	onChanged(player)
	task.delay(Bugs.WaveLength, function()
		if waves[player] == wave then
			endWave(player, ("The %s left. You earned %d Bug Shells."):format(wave.theme.name, wave.shells))
		end
	end)
end

-- Meteor Shower ------------------------------------------------------------
function BugService.useMeteor(player)
	local data = DataService.get(player)
	local wave = waves[player]
	if not data or (data.meteors or 0) < 1 then
		return false, "You have no Meteor Showers."
	end
	if not wave and BugService.bossMeteor and BugService.bossMeteor(player) then
		data.meteors -= 1 -- no garden attack right now, so it lands on the boss
		if BugService.onMeteor then
			task.spawn(BugService.onMeteor, player)
		end
		onChanged(player)
		return true
	end
	if not wave or wave.casting then
		return false, "Save it for when bugs attack!"
	end
	wave.casting = true
	wave.spawning = false
	data.meteors -= 1
	if BugService.onMeteor and not wave.tutorial then
		task.spawn(BugService.onMeteor, player) -- a stray one lands in the Wilds
	end
	local center = plotCenter(player)
	local look = BugService.meteorLook and BugService.meteorLook(player) or nil
	for i = 1, 14 do
		task.delay(i * 0.07, function()
			local ground = center + Vector3.new((rng:NextNumber() - 0.5) * 40, 1, (rng:NextNumber() - 0.5) * 50)
			local meteor = Instance.new("Part")
			meteor.Shape = Enum.PartType.Ball
			meteor.Size = Vector3.new(4, 4, 4)
			meteor.Color = Color3.fromRGB(255, 120, 30)
			meteor.Material = Enum.Material.Neon
			meteor.Anchored = true
			meteor.CanCollide = false
			meteor.Position = ground + Vector3.new(25, 70, 0)
			-- Funny looks (Silly Meteor Pack). Same meteor, different costume.
			local function extra(shape, size, offset, color, material)
				local p = Instance.new("Part")
				p.Shape = shape
				p.Size = size
				p.Color = color
				p.Material = material or Enum.Material.SmoothPlastic
				p.Massless = true
				p.CanCollide = false
				p.CanQuery = false
				p.CFrame = meteor.CFrame * offset
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = meteor, p
				weld.Parent = p
				p.Parent = meteor
			end
			if look == "Rubber Ducks" then
				meteor.Color = Color3.fromRGB(255, 220, 40)
				meteor.Material = Enum.Material.SmoothPlastic
				extra(Enum.PartType.Ball, Vector3.new(2.6, 2.6, 2.6), CFrame.new(0, 2.4, -1), Color3.fromRGB(255, 220, 40))
				extra(Enum.PartType.Block, Vector3.new(1.1, 0.5, 1.2), CFrame.new(0, 2.2, -2.5), Color3.fromRGB(255, 130, 20))
				extra(Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), CFrame.new(0.7, 2.9, -1.9), Color3.new(0, 0, 0))
				extra(Enum.PartType.Ball, Vector3.new(0.4, 0.4, 0.4), CFrame.new(-0.7, 2.9, -1.9), Color3.new(0, 0, 0))
			elseif look == "Disco Balls" then
				meteor.Color = Color3.fromRGB(210, 215, 230)
				meteor.Material = Enum.Material.Glass
				meteor.Reflectance = 0.5
				local sparkles = Instance.new("Sparkles")
				sparkles.SparkleColor = Color3.fromHSV(rng:NextNumber(), 0.8, 1)
				sparkles.Parent = meteor
				local light = Instance.new("PointLight")
				light.Color = Color3.fromHSV(rng:NextNumber(), 0.9, 1)
				light.Range = 24
				light.Brightness = 4
				light.Parent = meteor
			elseif look == "Giant Pizzas" then
				meteor.Shape = Enum.PartType.Cylinder
				meteor.Size = Vector3.new(0.7, 6, 6)
				meteor.Color = Color3.fromRGB(235, 190, 110)
				meteor.Material = Enum.Material.SmoothPlastic
				meteor.CFrame = CFrame.new(meteor.Position) * CFrame.Angles(0, 0, math.pi / 2)
				extra(Enum.PartType.Cylinder, Vector3.new(0.2, 5.2, 5.2), CFrame.new(0.4, 0, 0), Color3.fromRGB(245, 205, 70))
				for _ = 1, 5 do
					extra(Enum.PartType.Cylinder, Vector3.new(0.2, 1, 1), CFrame.new(0.55, rng:NextNumber(-1.8, 1.8), rng:NextNumber(-1.8, 1.8)), Color3.fromRGB(200, 40, 30))
				end
			else
				local fire = Instance.new("Fire")
				fire.Size = 8
				fire.Parent = meteor
			end
			meteor.Parent = folder
			local tween = TweenService:Create(meteor, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = ground })
			tween:Play()
			tween.Completed:Connect(function()
				local boom = Instance.new("Explosion")
				boom.BlastPressure = 0
				boom.BlastRadius = 8
				boom.DestroyJointRadiusPercent = 0
				boom.Position = ground
				boom.Parent = workspace
				meteor:Destroy()
			end)
		end)
	end
	task.delay(0.9, function()
		if waves[player] ~= wave then
			return
		end
		for _, bug in table.clone(wave.bugs) do
			if waves[player] ~= wave then
				break
			end
			if wave.tutorial then
				bug.part:Destroy()
			else
				killBug(player, wave, bug)
			end
		end
		if waves[player] == wave then
			if wave.tutorial then
				table.clear(wave.bugs)
				finishTutorial(player, true)
			else
				endWave(player, ("Meteor Shower! Swarm wiped out. You earned %d Bug Shells."):format(wave.shells))
			end
		end
	end)
	onChanged(player)
	return true
end

function BugService.grantMeteors(player, count)
	local data = DataService.get(player)
	if data then
		data.meteors = (data.meteors or 0) + count
		onChanged(player)
	end
end

-- Bugs stop moving and eating while a player watches an ad.
function BugService.setPaused(player, paused)
	if waves[player] then
		waves[player].paused = paused
	end
end

function BugService.view(player)
	local data = DataService.get(player)
	local wave = waves[player]
	return {
		bugs = wave and #wave.bugs or 0,
		active = wave ~= nil,
		tutorial = wave ~= nil and wave.tutorial or false,
		meteors = data and data.meteors or 0,
		nextWaveAt = nextWaveAt,
		nextIsMega = (attackCount + 1) % Bugs.MegaEvery == 0,
		label = wave and wave.theme.name or "Bugs",
		nextLabel = nextTheme.name,
		robotUntil = personal.owner == player and personal.untilTime or 0,
		guardianUntil = guardian.untilTime,
	}
end

function BugService.removePlayer(player)
	lastAttacked[player] = nil
	guardian.donors[player] = nil
	if personal.owner == player then
		releasePersonal()
	end
	local wave = waves[player]
	if wave then
		for _, bug in wave.bugs do
			bug.part:Destroy()
		end
		if wave.ring then
			wave.ring:Destroy()
		end
		waves[player] = nil
	end
end

-- Robots ---------------------------------------------------------------------
-- Builds a robot standing at `origin`. `accent` is its glow colour.
local function buildRobot(origin, accent, scale)
	scale = scale or 1
	local model = Instance.new("Model")
	model.Name = "Robot"
	local steel, darkSteel = Color3.fromRGB(170, 180, 195), Color3.fromRGB(80, 90, 105)
	local glows = {}
	local function piece(size, offset, color, glow, shape)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Size = size * scale
		p.Color = color
		p.Material = glow and Enum.Material.Neon or Enum.Material.Metal
		if shape then
			p.Shape = shape
		end
		p.Position = origin + offset * scale
		p.Parent = model
		if glow then
			table.insert(glows, p)
		end
		return p
	end
	piece(Vector3.new(1, 2.2, 1), Vector3.new(-0.8, 1.6, 0), darkSteel) -- legs
	piece(Vector3.new(1, 2.2, 1), Vector3.new(0.8, 1.6, 0), darkSteel)
	piece(Vector3.new(3.2, 3, 2), Vector3.new(0, 4.2, 0), steel) -- body
	piece(Vector3.new(1.2, 1.2, 0.3), Vector3.new(0, 4.4, 1.05), accent, true) -- chest light
	piece(Vector3.new(0.8, 2.6, 0.8), Vector3.new(-2.1, 4.3, 0), darkSteel) -- arms
	piece(Vector3.new(0.8, 2.6, 0.8), Vector3.new(2.1, 4.3, 0), darkSteel)
	local head = piece(Vector3.new(2.2, 1.8, 2), Vector3.new(0, 6.7, 0), steel)
	piece(Vector3.new(1.6, 0.4, 0.3), Vector3.new(0, 6.9, 1.05), Color3.fromRGB(255, 40, 40), true) -- laser visor
	piece(Vector3.new(0.2, 1.2, 0.2), Vector3.new(0, 8.2, 0), darkSteel) -- antenna
	piece(Vector3.new(0.6, 0.6, 0.6), Vector3.new(0, 9, 0), accent, true, Enum.PartType.Ball)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(13, 3)
	gui.StudsOffset = Vector3.new(0, 4.5 * scale, 0)
	gui.MaxDistance = 30
	gui.DistanceLowerLimit = 20
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = accent
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = head
	model.Parent = folder

	local robot = { model = model, head = head, label = label }
	-- Asleep robots are dull metal; awake ones glow.
	function robot.setAwake(awake)
		for _, p in glows do
			p.Material = awake and Enum.Material.Neon or Enum.Material.Metal
		end
	end
	return robot
end

local function pad(position, color, actionText, objectText, onTriggered)
	local p = Instance.new("Part")
	p.Name = "RobotPad"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.5, 6, 6)
	p.CFrame = CFrame.new(position + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored = true
	p.Color = color
	p.Material = Enum.Material.DiamondPlate
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = p
	prompt.Triggered:Connect(onTriggered)
	p.Parent = folder
	return p
end

-- Guardian Robot: a shared pot. Anyone can donate; when it is full the robot
-- wakes up and defends every garden.
local function donate(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if guardian.untilTime > os.time() then
		notify(player, "The Guardian Robot is already on duty!", Color3.fromRGB(150, 230, 255))
		return
	end
	local amount = math.min(Bugs.GuardianDonation, Bugs.GuardianGoal - guardian.pot, data.coins)
	if amount <= 0 then
		notify(player, "You have no Coins to donate.", Color3.fromRGB(255, 200, 120))
		return
	end
	data.coins -= amount
	guardian.pot += amount
	guardian.donors[player] = (guardian.donors[player] or 0) + amount
	notify(player, ("You gave %d Coins to the Guardian Robot. Thank you!"):format(amount), Color3.fromRGB(150, 230, 255))
	if guardian.pot >= Bugs.GuardianGoal then
		if BugService.onHelp then
			for donor in guardian.donors do
				for _, other in Players:GetPlayers() do
					task.spawn(BugService.onHelp, other, donor, "paid for the Guardian Robot")
				end
			end
		end
		local names = {}
		for donor in guardian.donors do
			if donor.Parent then
				table.insert(names, donor.DisplayName)
			end
		end
		guardian.pot = 0
		guardian.donors = {}
		guardian.untilTime = os.time() + Bugs.GuardianSeconds
		guardian.robot.setAwake(true)
		announce(("The GUARDIAN ROBOT is awake! It defends every garden for %d minutes. Thanks to %s!"):format(Bugs.GuardianSeconds // 60, table.concat(names, ", ")), Color3.fromRGB(90, 220, 255))
	end
	onChanged(player)
end

-- Personal Robot: one player at a time. It walks off to stand at that
-- player's garden.
local function placePersonal(origin)
	if personal.robot then
		personal.robot.model:Destroy()
	end
	personal.robot = buildRobot(origin, Color3.fromRGB(255, 200, 60), 1)
end

function releasePersonal()
	local owner = personal.owner
	personal.owner = nil
	personal.untilTime = 0
	placePersonal(PERSONAL_SPOT)
	personal.robot.setAwake(false)
	if owner and owner.Parent then
		notify(owner, "Your Personal Robot's shift is over.", Color3.fromRGB(255, 220, 120))
		onChanged(owner)
	end
end

local function startPersonal(player)
	local plot = PlotService.getPlot(player)
	if not plot then
		return false
	end
	if personal.owner == player then
		personal.untilTime += Bugs.PersonalSeconds -- hiring again adds time
	else
		personal.owner = player
		personal.untilTime = os.time() + Bugs.PersonalSeconds
		local base = plot.model.Base
		placePersonal(base.Position + Vector3.new(base.Size.X / 2 + 5, 0, base.Size.Z / 2 - 5))
		personal.robot.setAwake(true)
		announce(("%s hired the Personal Robot!"):format(player.DisplayName), Color3.fromRGB(255, 200, 60))
	end
	notify(player, "The Personal Robot is guarding your garden! It zaps anything that attacks.", Color3.fromRGB(255, 220, 120), true)
	onChanged(player)
	return true
end

local function personalBusy(player)
	if personal.owner and personal.owner ~= player and personal.untilTime > os.time() then
		notify(player, ("%s has the Personal Robot for %s more."):format(personal.owner.DisplayName, clock(personal.untilTime - os.time())), Color3.fromRGB(255, 200, 120))
		return true
	end
	return false
end

local function hireWithCoins(player)
	local data = DataService.get(player)
	if not data or personalBusy(player) then
		return
	end
	if data.coins < Bugs.PersonalCost then
		notify(player, ("The Personal Robot costs %s Coins."):format(coinText(Bugs.PersonalCost)), Color3.fromRGB(255, 200, 120))
		return
	end
	data.coins -= Bugs.PersonalCost
	if not startPersonal(player) then
		data.coins += Bugs.PersonalCost -- no garden: refund
	end
end

BugService.hireRobot = hireWithCoins -- the defense store's button

-- Uses one saved Robux pass if the robot is free (or already this player's).
local function usePass(player)
	local data = DataService.get(player)
	if not data or (data.robotPasses or 0) < 1 then
		return false
	end
	if personal.owner and personal.owner ~= player and personal.untilTime > os.time() then
		return false
	end
	if startPersonal(player) then
		data.robotPasses -= 1
		return true
	end
	return false
end

-- Called by StoreService when the Robux product is bought.
function BugService.grantRobotPass(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	data.robotPasses = (data.robotPasses or 0) + 1
	if not usePass(player) then
		notify(player, "Robot pass saved! It starts by itself as soon as the Personal Robot is free.", Color3.fromRGB(255, 220, 120), true)
	end
end

local function hireWithRobux(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if (data.robotPasses or 0) > 0 then
		if not usePass(player) then
			personalBusy(player)
		end
		return
	end
	if personalBusy(player) then
		return -- don't sell a pass that can't be used right now
	end
	MarketplaceService:PromptProductPurchase(player, Products.Robot.id)
end

local function buildRobots()
	guardian.robot = buildRobot(GUARDIAN_SPOT, Color3.fromRGB(90, 220, 255), 1.6)
	guardian.robot.setAwake(false)
	pad(GUARDIAN_SPOT + Vector3.new(0, 0, 7), Color3.fromRGB(60, 130, 170), ("Donate %d Coins"):format(Bugs.GuardianDonation), "Guardian Robot", donate)

	placePersonal(PERSONAL_SPOT)
	personal.robot.setAwake(false)
	pad(PERSONAL_SPOT + Vector3.new(-4, 0, 7), Color3.fromRGB(170, 140, 50), ("Hire: %s Coins"):format(coinText(Bugs.PersonalCost)), "Personal Robot", hireWithCoins)
	if Products.Robot.id ~= 0 then
		pad(PERSONAL_SPOT + Vector3.new(4, 0, 7), Color3.fromRGB(60, 170, 90), ("Hire: %d Robux"):format(Products.Robot.price), "Personal Robot", hireWithRobux)
	end
end

-- Once a second: countdowns, labels, shifts ending, saved passes starting.
local function robotTick()
	local now = os.time()
	if guardian.untilTime > 0 and guardian.untilTime <= now then
		guardian.untilTime = 0
		guardian.robot.setAwake(false)
		announce("The Guardian Robot went back to sleep. Donate to wake it again!", Color3.fromRGB(90, 220, 255))
	end
	if guardian.untilTime > now then
		guardian.robot.label.Text = ("GUARDIAN ROBOT\nDefending everyone  %s"):format(clock(guardian.untilTime - now))
	else
		guardian.robot.label.Text = ("GUARDIAN ROBOT\n%s / %s Coins donated"):format(coinText(guardian.pot), coinText(Bugs.GuardianGoal))
	end

	if personal.owner and (personal.untilTime <= now or not personal.owner.Parent) then
		releasePersonal()
	end
	if personal.owner then
		personal.robot.label.Text = ("%s's Robot\n%s"):format(personal.owner.DisplayName, clock(personal.untilTime - now))
	else
		personal.robot.label.Text = Products.Robot.id ~= 0
			and ("PERSONAL ROBOT\n%s Coins or %d Robux"):format(coinText(Bugs.PersonalCost), Products.Robot.price)
			or ("PERSONAL ROBOT\n%s Coins"):format(coinText(Bugs.PersonalCost))
		-- The robot is free: start the shift of anyone holding a saved pass.
		for _, player in Players:GetPlayers() do
			if usePass(player) then
				break
			end
		end
	end
end

-- Pet combat ---------------------------------------------------------------
local function zap(from, to, color)
	local distance = (to - from).Magnitude
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(0.3, 0.3, distance)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	beam.Parent = folder
	Debris:AddItem(beam, 0.15)
end

local function nearest(wave, position, hitsFlying, exclude)
	local best, bestDistance = nil, math.huge
	for _, bug in wave.bugs do
		if (hitsFlying or not bug.info.flying) and not (exclude and exclude[bug]) then
			local d = (bug.part.Position - position).Magnitude
			if d < bestDistance then
				best, bestDistance = bug, d
			end
		end
	end
	return best
end

-- Water blaster: hurts the attacker nearest to `from` within `range`, in
-- anyone's garden. Returns where it was hit, or nil if nothing is in reach.
function BugService.blast(player, from, range, amount)
	local bestOwner, bestWave, best, bestDistance = nil, nil, nil, range
	for owner, wave in waves do
		for _, bug in wave.bugs do
			local d = (bug.part.Position - from).Magnitude
			if d <= bestDistance then
				bestOwner, bestWave, best, bestDistance = owner, wave, bug, d
			end
		end
	end
	if not best then
		return nil
	end
	local position = best.part.Position
	damage(bestOwner, bestWave, best, amount, player)
	return position
end

-- Confetti Blaster: hurts up to `max` attackers within `range` of `from`, in
-- anyone's garden. Returns the places that were hit (empty if none).
function BugService.blastMany(player, from, range, amount, max)
	local found = {}
	for owner, wave in waves do
		for _, bug in wave.bugs do
			local d = (bug.part.Position - from).Magnitude
			if d <= range then
				table.insert(found, { owner = owner, wave = wave, bug = bug, d = d })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	local hits = {}
	for i = 1, math.min(max, #found) do
		local f = found[i]
		table.insert(hits, f.bug.part.Position)
		if waves[f.owner] == f.wave then -- the wave may have ended on an earlier hit
			damage(f.owner, f.wave, f.bug, amount, player)
		end
	end
	return hits
end

-- Where the attackers in `owner`'s garden are right now (for smashing decor).
function BugService.bugPositions(owner)
	local list = {}
	local wave = waves[owner]
	if wave and not wave.tutorial then
		for _, bug in wave.bugs do
			if not bug.info.flying then
				table.insert(list, bug.part.Position)
			end
		end
	end
	return list
end

-- Garden gnomes: hurts the attacker in `owner`'s garden nearest to `from`.
-- Returns where it was hit, or nil when that garden is not under attack.
function BugService.gnomeStrike(owner, from, amount)
	local wave = waves[owner]
	if not wave or wave.paused then
		return nil
	end
	local best, bestDistance = nil, 90
	for _, bug in wave.bugs do
		local d = (bug.part.Position - from).Magnitude
		if d < bestDistance then
			best, bestDistance = bug, d
		end
	end
	if not best then
		return nil
	end
	local position = best.part.Position
	damage(owner, wave, best, amount, owner)
	return position
end

-- Robots that are switched on right now, for the boss fight.
function BugService.robotShooters()
	local list = {}
	if guardian.untilTime > os.time() and guardian.robot then
		table.insert(list, { from = guardian.robot.head.Position, damage = Bugs.GuardianDamage, color = Color3.fromRGB(90, 220, 255) })
	end
	if personal.owner and personal.robot then
		table.insert(list, { from = personal.robot.head.Position, damage = Bugs.PersonalDamage, color = Color3.fromRGB(255, 40, 40), by = personal.owner })
	end
	return list
end

local FIGHT_TICK = 0.5
local function fightTick(now)
	for player, wave in waves do
		if wave.paused then
			continue
		end
		-- Burn and poison
		for _, bug in table.clone(wave.bugs) do
			if waves[player] ~= wave then
				break
			end
			if bug.dotUntil > now then
				damage(player, wave, bug, bug.dot * FIGHT_TICK)
			end
			if bug.zapped and bug.zapped > 0 and waves[player] == wave and table.find(wave.bugs, bug) then
				local amount = bug.zapped
				bug.zapped = 0
				damage(player, wave, bug, amount)
			end
		end
		if waves[player] ~= wave then
			continue
		end
		-- The owner's pets always fight. Other players' pets join in while
		-- that player stands in or near the garden.
		local fighters = {}
		local center = plotCenter(player)
		for _, other in Players:GetPlayers() do
			local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			local near = root and center and (root.Position - center).Magnitude < Bugs.HelpRange
			-- Teammates' pets defend each other's gardens from anywhere.
			local teammate = other ~= player and other.Team ~= nil and other.Team == player.Team
			if other == player or near or teammate then
				for _, fighter in PetService.getFighters(other) do
					fighter.by = other
					if teammate and not near and center then
						fighter.from = center + Vector3.new(0, 14, 0) -- their shots arrive from above the garden
					end
					table.insert(fighters, fighter)
				end
			end
		end
		for _, fighter in fighters do
			if waves[player] ~= wave then
				break
			end
			local from = fighter.from or fighter.part.Position
			local target = nearest(wave, from, fighter.hitsFlying)
			if not target or (target.part.Position - from).Magnitude > Bugs.PetRange then
				continue
			end
			local power = fighter.power and Powers.ByName[fighter.power]
			local color = power and power.color or Color3.new(1, 1, 1)
			local hit = fighter.damage * FIGHT_TICK
			local targetPosition = target.part.Position
			zap(from, targetPosition, color)
			if power then
				if power.slow then
					target.slowUntil, target.slowFactor = now + 2, 1 - power.slow
				end
				if power.pull then
					target.slowUntil, target.slowFactor = now + 2, 0.3
				end
				if power.freeze then
					target.frozenUntil = now + power.freeze
				end
				if power.burn then
					target.dotUntil, target.dot = now + 3, power.burn
				end
				if power.poison then
					target.dotUntil, target.dot = now + 5, power.poison
				end
				local others = {}
				if power.splash then
					for _, bug in wave.bugs do
						if bug ~= target and (bug.part.Position - targetPosition).Magnitude <= power.splash then
							table.insert(others, bug)
						end
					end
				end
				if power.chain then
					local seen = { [target] = true }
					local last = targetPosition
					for _ = 1, power.chain do
						local nextBug = nearest(wave, last, true, seen)
						if not nextBug then
							break
						end
						seen[nextBug] = true
						zap(last, nextBug.part.Position, color)
						last = nextBug.part.Position
						table.insert(others, nextBug)
					end
				end
				for _, bug in others do
					if waves[player] ~= wave then
						break
					end
					if power.freeze then
						bug.frozenUntil = now + power.freeze
					end
					damage(player, wave, bug, hit * 0.5, fighter.by)
				end
			end
			if waves[player] == wave then
				damage(player, wave, target, hit, fighter.by)
			end
		end
		-- Robots: the Guardian covers every garden, the Personal Robot only its owner's.
		local shooters = {}
		if guardian.untilTime > os.time() then
			table.insert(shooters, { from = guardian.robot.head.Position, damage = Bugs.GuardianDamage, color = Color3.fromRGB(90, 220, 255) })
		end
		if personal.owner == player and personal.robot then
			table.insert(shooters, { from = personal.robot.head.Position, damage = Bugs.PersonalDamage, color = Color3.fromRGB(255, 40, 40) })
		end
		for _, shooter in shooters do
			if waves[player] ~= wave then
				break
			end
			local target = nearest(wave, shooter.from, true)
			if target then
				zap(shooter.from, target.part.Position, shooter.color)
				damage(player, wave, target, shooter.damage * wave.tough * FIGHT_TICK, player) -- robots keep up with tougher swarms
			end
		end
	end
end

-- Once a second: bugs bite the players they have reached. Several bugs hurt
-- more, up to Bugs.BiteMax, so being swarmed means run or get knocked out.
local safeUntil = setmetatable({}, { __mode = "k" }) -- [character] = os.clock() when bites start to count
local function biteTick(now)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 or Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude >= GameConfig.Wilds.Inner then
			continue
		end
		if not safeUntil[character] then
			safeUntil[character] = now + Bugs.BiteGrace -- a fresh character
		end
		if now < safeUntil[character] then
			continue
		end
		local hurt, limit, biters = 0, 0, nil
		for _, wave in waves do
			if wave.tutorial or wave.paused then
				continue
			end
			for _, bug in wave.bugs do
				local position = bug.part.Position
				local flat = Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z)
				if flat.Magnitude <= Bugs.BiteRange and now >= bug.frozenUntil then
					hurt += bug.info.bite * wave.bite
					limit = math.max(limit, Bugs.BiteMax * wave.bite)
					biters = wave
				end
			end
		end
		if biters then
			humanoid:TakeDamage(math.min(hurt, limit))
			biters.warned = biters.warned or {}
			if not biters.warned[player] then
				biters.warned[player] = true
				notify(player, ("The %s are biting you! Keep moving!"):format(biters.theme.name), Color3.fromRGB(255, 110, 90), true)
			end
		end
	end
end

local function moveBugs(dt, now)
	for player, wave in waves do
		if wave.paused then
			continue
		end
		for _, bug in wave.bugs do
			if now < bug.frozenUntil then
				bug.part.Material = Enum.Material.Ice
				continue
			end
			bug.part.Material = bug.material
			local position = bug.part.Position
			if bug.hunting then
				local prey = findPrey(player, position)
				if prey then
					bug.target = prey.Position
				else
					pickTarget(player, wave, bug)
				end
			end
			-- Ground attackers have to chew through the garden fence first. Once
			-- one is in, it can chase a player back out.
			local fence = BugService.fence
			if fence and not wave.tutorial and not bug.info.flying and not bug.inside and fence.blocks(player, position) then
				local bite = fence.chew(player, dt)
				if bite > 0 then
					bug.zapped = (bug.zapped or 0) + bite -- the Laser Fence bites back (applied in fightTick)
				end
				continue
			end
			local goal = Vector3.new(bug.target.X, bug.height, bug.target.Z)
			local offset = goal - position
			local speed = bug.speed * (now < bug.slowUntil and bug.slowFactor or 1)
			if offset.Magnitude > (bug.hunting and 3 or 1.5) then
				-- Move by CFrame (not Position) so welded fins, ears and domes come along.
				bug.part.CFrame = bug.part.CFrame.Rotation + (position + offset.Unit * math.min(offset.Magnitude, speed * dt))
				if not bug.inside and not bug.info.flying then
					local base = PlotService.getPlot(player).model.Base
					local away = bug.part.Position - base.Position
					bug.inside = math.abs(away.X) < base.Size.X / 2 and math.abs(away.Z) < base.Size.Z / 2
				end
			elseif bug.hunting then
				continue -- close enough: biteTick does the rest
			elseif bug.targetTile then
				bug.eating += dt
				if bug.eating >= Bugs.EatSeconds then
					if wave.eaten < wave.eatLimit then
						local seed = PlotService.eatTile(player, bug.targetTile)
						if seed then
							wave.eaten += 1
							notify(player, ("A %s ate your %s! (%d of %d max this wave)"):format(wave.theme.one, seed, wave.eaten, wave.eatLimit), Color3.fromRGB(255, 120, 120))
						end
					end
					pickTarget(player, wave, bug)
				end
			else
				pickTarget(player, wave, bug)
			end
		end
	end
end

function BugService.start(deps, plotService, petService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	track = deps.track
	PlotService = plotService
	PetService = petService

	folder = Instance.new("Folder")
	folder.Name = "Bugs"
	folder.Parent = workspace

	local sinceFight, sinceBite = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		moveBugs(dt, now)
		sinceFight += dt
		if sinceFight >= FIGHT_TICK then
			sinceFight = 0
			fightTick(now)
		end
		sinceBite += dt
		if sinceBite >= 1 then
			sinceBite = 0
			biteTick(now)
		end
	end)

	buildRobots()
	task.spawn(function()
		while true do
			robotTick()
			task.wait(1)
		end
	end)

	nextWaveAt = os.time() + Bugs.FirstWaveDelay
	task.spawn(function()
		while true do
			task.wait(math.max(1, nextWaveAt - os.time()))
			local weekend = GameConfig.isSwarmWeekend(os.time())
			-- One garden is attacked at a time and players take turns, so
			-- everyone else is free to run over and help. More players means
			-- shorter gaps, so each garden still gets attacked regularly.
			local everyone = Players:GetPlayers()
			local gap = (weekend and Bugs.WaveEvery or Bugs.RaidEvery) / math.max(1, #everyone)
			nextWaveAt = os.time() + math.max(Bugs.MinWaveGap, math.floor(gap))

			attackCount += 1
			-- This attack uses the theme the countdown promised; then pick a
			-- different one for next time.
			local theme = nextTheme
			repeat
				nextTheme = Bugs.Themes[rng:NextInteger(1, #Bugs.Themes)]
			until nextTheme ~= theme
			-- During a holiday event, half the attacks are the holiday's own.
			local holidayTheme = BugService.holidayTheme and BugService.holidayTheme()
			if holidayTheme and theme ~= holidayTheme and rng:NextNumber() < 0.5 then
				nextTheme = holidayTheme
			end
			if attackCount % Bugs.MegaEvery == 0 then
				-- MEGA SWARM: every garden at once, double Bug Shells.
				announce(("MEGA %s! Every garden is under attack! Double Bug Shells!"):format(theme.title), Color3.fromRGB(255, 60, 200))
				for _, player in everyone do
					startWeekendWave(player, (not weekend) and Bugs.RaidScale or nil, true, theme)
					onChanged(player)
				end
				continue
			end

			local target = nil
			table.sort(everyone, function(a, b)
				return (lastAttacked[a] or 0) < (lastAttacked[b] or 0)
			end)
			for _, player in everyone do
				local data = DataService.get(player)
				if data and data.tutorialDone and not waves[player] and PlotService.getPlot(player) then
					target = player
					break
				end
			end
			if target then
				lastAttacked[target] = os.clock()
				startWeekendWave(target, (not weekend) and Bugs.RaidScale or nil, false, theme)
				for _, player in everyone do
					if player ~= target then
						notify(player, ("%s! %s's garden is under attack! Look for the red ring and go help for Bug Shells."):format(theme.title, target.DisplayName), Color3.fromRGB(255, 120, 90), true)
					end
				end
			end
			for _, player in everyone do
				onChanged(player)
			end
		end
	end)
end

return BugService
