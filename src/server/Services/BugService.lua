-- Swarm bugs: the first-time invasion, weekend waves, pet combat with
-- Powers, swatting, and the Meteor Shower.
--
-- Fair-play rules enforced here:
--   * Opening-invasion bugs never eat anything. A new player cannot lose.
--   * Weekend bugs eat at most Bugs.MaxEatenPerWave plants per plot and never
--     touch Legendary or Mythic plants.
--   * Bugs only attack plots whose owner is online.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bugs = require(ReplicatedStorage.Shared.Bugs)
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

local function plotCenter(player)
	local plot = PlotService.getPlot(player)
	return plot and plot.model.Base.Position
end

local function randomPointOnPlot(player)
	local plot = PlotService.getPlot(player)
	local base = plot.model.Base
	return base.Position + Vector3.new((rng:NextNumber() - 0.5) * base.Size.X * 0.8, 1.5, (rng:NextNumber() - 0.5) * base.Size.Z * 0.8)
end

local function pickTarget(player, wave, bug)
	bug.targetTile = nil
	bug.eating = 0
	if not wave.tutorial and wave.eaten < Bugs.MaxEatenPerWave then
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
			endWave(player, ("Swarm defeated! You earned %d Bug Shells."):format(wave.shells))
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

local function spawnBug(player, wave, kind)
	local info = Bugs.Types[kind]
	local center = plotCenter(player)
	if not center then
		return
	end
	local angle = rng:NextNumber() * math.pi * 2
	local height = info.flying and 7 or 1.5
	local part = Instance.new("Part")
	part.Name = kind
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(info.size, info.size, info.size)
	part.Color = info.color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.Position = center + Vector3.new(math.cos(angle) * 55, height, math.sin(angle) * 55)
	-- Angry face (always turned toward the camera).
	local face = Instance.new("BillboardGui")
	face.Name = "Face"
	face.Size = UDim2.fromScale(info.size, info.size)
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
	click.MaxActivationDistance = 48
	click.Parent = part
	part.Parent = folder

	local bug = {
		part = part,
		info = info,
		hp = info.hp * (wave.tutorial and 1 or Bugs.WaveHpScale),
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

local function startWave(player, tutorial)
	if waves[player] or not PlotService.getPlot(player) then
		return nil
	end
	local wave = { bugs = {}, tutorial = tutorial, eaten = 0, shells = 0, paused = false, startedAt = os.clock(), spawning = false, helpers = {} }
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
	task.wait(Bugs.TutorialDelay)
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
	task.delay(6, function()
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
local function startWeekendWave(player, scale, mega)
	local data = DataService.get(player)
	if not data or not data.tutorialDone then
		return
	end
	local wave = startWave(player, false)
	if not wave then
		return
	end
	for kind, count in Bugs.Wave do
		for _ = 1, math.ceil(count * (scale or 1)) do
			spawnBug(player, wave, kind)
		end
	end
	wave.mult = mega and Bugs.MegaShellMultiplier or 1
	notify(player, (mega and "MEGA SWARM! Double Bug Shells! Bugs are" or scale and "A bug raid is" or "A bug SWARM is") .. " attacking your garden! Tap the bugs and let your pets fight!", Color3.fromRGB(255, 90, 90), true)
	onChanged(player)
	task.delay(Bugs.WaveLength, function()
		if waves[player] == wave then
			endWave(player, ("The swarm left. You earned %d Bug Shells."):format(wave.shells))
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
	if not wave or wave.casting then
		return false, "Save it for when bugs attack!"
	end
	wave.casting = true
	wave.spawning = false
	data.meteors -= 1
	local center = plotCenter(player)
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
			local fire = Instance.new("Fire")
			fire.Size = 8
			fire.Parent = meteor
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
	}
end

function BugService.removePlayer(player)
	lastAttacked[player] = nil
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
			if other == player or (root and center and (root.Position - center).Magnitude < Bugs.HelpRange) then
				for _, fighter in PetService.getFighters(other) do
					fighter.by = other
					table.insert(fighters, fighter)
				end
			end
		end
		for _, fighter in fighters do
			if waves[player] ~= wave then
				break
			end
			local from = fighter.part.Position
			local target = nearest(wave, from, fighter.hitsFlying)
			if not target then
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
			bug.part.Material = Enum.Material.SmoothPlastic
			local position = bug.part.Position
			local goal = Vector3.new(bug.target.X, bug.height, bug.target.Z)
			local offset = goal - position
			local speed = bug.info.speed * (now < bug.slowUntil and bug.slowFactor or 1)
			if offset.Magnitude > 1.5 then
				bug.part.Position = position + offset.Unit * math.min(offset.Magnitude, speed * dt)
			elseif bug.targetTile then
				bug.eating += dt
				if bug.eating >= Bugs.EatSeconds then
					if wave.eaten < Bugs.MaxEatenPerWave then
						local seed = PlotService.eatTile(player, bug.targetTile)
						if seed then
							wave.eaten += 1
							notify(player, ("A bug ate your %s! (%d of %d max this wave)"):format(seed, wave.eaten, Bugs.MaxEatenPerWave), Color3.fromRGB(255, 120, 120))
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

	local sinceFight = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		moveBugs(dt, now)
		sinceFight += dt
		if sinceFight >= FIGHT_TICK then
			sinceFight = 0
			fightTick(now)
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
			if attackCount % Bugs.MegaEvery == 0 then
				-- MEGA SWARM: every garden at once, double Bug Shells.
				announce("MEGA SWARM! Every garden is under attack! Double Bug Shells!", Color3.fromRGB(255, 60, 200))
				for _, player in everyone do
					startWeekendWave(player, (not weekend) and Bugs.RaidScale or nil, true)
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
				startWeekendWave(target, (not weekend) and Bugs.RaidScale or nil)
				for _, player in everyone do
					if player ~= target then
						notify(player, ("%s's garden is under attack! Look for the red ring and go help for Bug Shells."):format(target.DisplayName), Color3.fromRGB(255, 120, 90), true)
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
