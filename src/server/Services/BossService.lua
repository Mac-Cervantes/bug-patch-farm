-- Boss fight. On boss days a giant boss stomps into the plaza and every
-- player on the server teams up to beat it: pets and robots shoot it, anyone
-- can tap it, and a Meteor Shower takes off a big chunk of health.
--
-- Rules that must stay true:
--   * Nobody loses anything to a boss. It never eats plants.
--   * Rewards are free for everyone who did damage. Nothing here is sold.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bugs = require(ReplicatedStorage.Shared.Bugs)
local AttackerModels = require(ReplicatedStorage.Shared.AttackerModels)
local Powers = require(ReplicatedStorage.Shared.Powers)

local BossService = {}

local DataService, onChanged, notify, announce, PetService, BugService
local rng = Random.new()
local folder
local boss = nil -- the boss in the plaza right now, if any
local nextBossAt = 0
local nextTheme = Bugs.Themes[1]
-- Every boss that can turn up on a boss day: one per attack theme, plus the Boogie Man.
local POOL = table.clone(Bugs.Themes)
table.insert(POOL, Bugs.DiscoTheme)
local lastTap = {}

local ARENA = Vector3.new(0, 0, 60) -- open grass just in front of the plaza
local TICK = 0.5

-- Boss days are Sundays, counted in US Central time.
function BossService.isBossDay(unixTime)
	return tonumber(os.date("!%w", unixTime - 6 * 3600)) == 0
end

local function bossInfo(theme)
	return Bugs.Bosses[theme.name] or Bugs.Bosses.Bugs
end

function BossService.view()
	return {
		active = boss ~= nil,
		name = boss and boss.info.name or nil,
		day = BossService.isBossDay(os.time()),
		nextAt = nextBossAt,
		nextName = bossInfo(nextTheme).name,
	}
end

local function syncAll()
	for _, player in Players:GetPlayers() do
		onChanged(player)
	end
end

local function updateBar()
	local fraction = math.clamp(boss.hp / boss.maxHp, 0, 1)
	boss.fill.Size = UDim2.fromScale(fraction, 1)
	boss.hpLabel.Text = ("%d / %d"):format(math.ceil(math.max(0, boss.hp)), boss.maxHp)
end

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

local function boom(position, radius)
	local explosion = Instance.new("Explosion")
	explosion.BlastPressure = 0
	explosion.BlastRadius = radius
	explosion.DestroyJointRadiusPercent = 0
	explosion.Position = position
	explosion.Parent = workspace
end

-- A gold crown for everyone who helped win. It lasts until they respawn.
local function giveCrown(player, color)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head or head:FindFirstChild("BossCrown") then
		return
	end
	local crown = Instance.new("Part")
	crown.Name = "BossCrown"
	crown.Shape = Enum.PartType.Cylinder -- cylinders lie along X, so stand it up
	crown.Size = Vector3.new(0.7, 1.5, 1.5)
	crown.Color = Color3.fromRGB(255, 205, 50)
	crown.Material = Enum.Material.Neon
	crown.CanCollide = false
	crown.CanQuery = false
	crown.Massless = true
	crown.CFrame = head.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local gem = Instance.new("Part")
	gem.Shape = Enum.PartType.Ball
	gem.Size = Vector3.new(0.6, 0.6, 0.6)
	gem.Color = color
	gem.Material = Enum.Material.Neon
	gem.CanCollide = false
	gem.CanQuery = false
	gem.Massless = true
	gem.CFrame = head.CFrame * CFrame.new(0, 1.1, -0.75)
	gem.Parent = crown
	local gemWeld = Instance.new("WeldConstraint")
	gemWeld.Part0, gemWeld.Part1 = crown, gem
	gemWeld.Parent = gem
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = head, crown
	weld.Parent = crown
	crown.Parent = player.Character
end

local function finish(won)
	local fight = boss
	if not fight then
		return
	end
	boss = nil
	local info = fight.info
	local position = fight.root.Position
	fight.root:Destroy()
	if fight.floor then
		fight.floor:Destroy()
	end
	workspace:SetAttribute("DanceFever", false)

	local best, bestDamage = nil, 0
	for player, dealt in fight.damage do
		if player.Parent and dealt > bestDamage then
			best, bestDamage = player, dealt
		end
	end

	if won then
		for i = 1, 6 do
			task.delay(i * 0.15, boom, position + Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(0, 8), rng:NextNumber(-8, 8)), 10)
		end
		announce(("%s DEFEATED!%s"):format(info.name:upper(), best and (" Top hitter: " .. best.DisplayName) or ""), Color3.fromRGB(255, 220, 80))
	else
		announce(("The %s got away! It will be back."):format(info.name), Color3.fromRGB(255, 150, 90))
	end

	-- Everyone who helped can thank the player who did the most damage.
	if won and BossService.onHelp then
		local top, most = nil, 0
		for player, dealt in fight.damage do
			if player.Parent and dealt > most then
				top, most = player, dealt
			end
		end
		for player in fight.damage do
			if top and player ~= top then
				task.spawn(BossService.onHelp, player, top, "led the boss fight")
			end
		end
	end
	for player, dealt in fight.damage do
		local data = player.Parent and dealt > 0 and DataService.get(player)
		if not data then
			continue
		end
		local shells = won and Bugs.BossShells or Bugs.BossEscapeShells
		data.bugShells = (data.bugShells or 0) + shells
		if won then
			data.bossWins = data.bossWins or {}
			local wins = (data.bossWins[fight.theme.name] or 0) + 1
			data.bossWins[fight.theme.name] = wins
			pcall(giveCrown, player, fight.color)
			if BossService.onWin then
				pcall(BossService.onWin, player)
			end
			-- The mini boss pet: a free lucky drop, and a sure thing by the
			-- fifth win for anyone who still does not have it.
			local owns = info.pet and data.petIndex and data.petIndex[info.pet]
			local lucky = rng:NextNumber() < Bugs.BossPetChance
			if info.pet and (lucky or (not owns and wins >= Bugs.BossPetPity)) then
				PetService.grantPet(player, info.pet)
				notify(player, ("BOSS PET! You got the %s!"):format(info.pet), Color3.fromRGB(255, 60, 120), true)
				announce(("%s won the %s boss pet!"):format(player.DisplayName, info.pet), Color3.fromRGB(255, 60, 120))
			else
				notify(player, ("You helped beat the %s! +%d Bug Shells and a crown."):format(info.name, shells), Color3.fromRGB(255, 220, 80), true)
			end
		else
			notify(player, ("+%d Bug Shells for fighting the %s."):format(shells, info.name), Color3.fromRGB(255, 200, 120))
		end
	end
	syncAll()
end

local function hurt(amount, by)
	if not boss or amount <= 0 then
		return
	end
	boss.hp -= amount
	if by then
		boss.damage[by] = (boss.damage[by] or 0) + amount
	end
	if boss.hp <= 0 then
		finish(true)
	else
		updateBar()
	end
end

local function nearBoss(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and boss ~= nil and (root.Position - boss.root.Position).Magnitude <= Bugs.BossRange
end

-- Water blaster: sprays the boss if it is within `range` of `from`.
-- Returns where it was hit, or nil.
function BossService.blast(player, from, range, amount)
	if not boss or (boss.root.Position - from).Magnitude > range + Bugs.BossSize then
		return nil
	end
	local position = boss.root.Position
	hurt(amount, player)
	return position
end

-- A Meteor Shower used while the boss is out lands on the boss.
-- Returns true when it was used.
function BossService.meteor(player)
	if not boss then
		return false
	end
	local fight = boss
	for i = 1, 8 do
		task.delay(i * 0.1, function()
			if boss == fight then
				boom(fight.root.Position + Vector3.new(rng:NextNumber(-7, 7), rng:NextNumber(-3, 6), rng:NextNumber(-7, 7)), 9)
			end
		end)
	end
	announce(("%s dropped a Meteor Shower on the %s!"):format(player.DisplayName, fight.info.name), Color3.fromRGB(255, 150, 60))
	hurt(fight.maxHp * Bugs.BossMeteorPercent, player)
	return true
end

-- Kings and queens wear a big gold crown on the highest part of the model.
local function crownBoss(root)
	local top, topY = root, root.Position.Y + root.Size.Y / 2
	for _, child in root:GetChildren() do
		if child:IsA("BasePart") and child.Position.Y + child.Size.Y / 2 > topY then
			top, topY = child, child.Position.Y + child.Size.Y / 2
		end
	end
	local width = math.clamp(math.min(top.Size.X, top.Size.Z) * 0.8, 2, 9)
	local centre = Vector3.new(top.Position.X, topY, top.Position.Z)
	local gold = Color3.fromRGB(255, 205, 40)
	local function add(size, position, color, material, shape)
		local p = Instance.new("Part")
		p.Name = "BossCrownPiece"
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Position = position
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		p.Parent = root
		return p
	end
	local band = width * 0.28
	add(Vector3.new(width, band, width), centre + Vector3.new(0, band / 2, 0), gold, Enum.Material.Metal)
	-- Points around the rim, each tipped with a jewel.
	local jewels = { Color3.fromRGB(255, 50, 70), Color3.fromRGB(70, 150, 255), Color3.fromRGB(80, 230, 120) }
	local n = 0
	for _, x in { -1, 0, 1 } do
		for _, z in { -1, 0, 1 } do
			if x ~= 0 or z ~= 0 then
				n += 1
				local spot = centre + Vector3.new(x * width * 0.4, band, z * width * 0.4)
				local tall = width * ((x == 0 or z == 0) and 0.45 or 0.3)
				add(Vector3.new(width * 0.18, tall, width * 0.18), spot + Vector3.new(0, tall / 2, 0), gold, Enum.Material.Metal)
				add(Vector3.new(width * 0.2, width * 0.2, width * 0.2), spot + Vector3.new(0, tall + width * 0.06, 0), jewels[n % 3 + 1], Enum.Material.Neon, Enum.PartType.Ball)
			end
		end
	end
end

-- The Boogie Man: very tall and thin, purple disco suit, white bell-bottoms,
-- gold platform shoes, a mirror-ball head with star sunglasses and a big
-- grin. Funny, not scary. Returns the root and the two shoulder joints so
-- the dance can swing his long arms.
local function buildBoogie()
	local purple = Color3.fromRGB(150, 60, 220)
	local gold = Color3.fromRGB(255, 205, 50)
	local white = Color3.fromRGB(250, 250, 250)
	local root = Instance.new("Part")
	root.Size = Vector3.new(3.2, 6, 2)
	root.Color = purple
	root.Material = Enum.Material.Fabric
	root.Anchored = true
	root.CFrame = CFrame.new()
	local function add(size, offset, color, material, shape, weldTo)
		local p = Instance.new("Part")
		if shape then
			p.Shape = shape
		end
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = typeof(offset) == "CFrame" and offset or CFrame.new(offset)
		if weldTo ~= false then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = weldTo or root, p
			weld.Parent = p
		end
		p.Parent = root
		return p
	end
	local ball, cyl = Enum.PartType.Ball, Enum.PartType.Cylinder
	local up = CFrame.Angles(0, 0, math.pi / 2)
	-- Suit: gold lapels, open collar, big gold medallion.
	for _, side in { -1, 1 } do
		add(Vector3.new(0.7, 3.4, 0.2), CFrame.new(side * 0.7, 1.2, -1.05) * CFrame.Angles(0, 0, side * math.rad(-14)), gold, Enum.Material.Metal)
		-- Long legs in white bell-bottoms, on gold platform shoes.
		add(Vector3.new(1.1, 8, 1.1), Vector3.new(side * 0.9, -7, 0), white, Enum.Material.Fabric)
		add(Vector3.new(1.6, 1.6, 1.6), Vector3.new(side * 0.9, -11, 0), white, Enum.Material.Fabric)
		add(Vector3.new(2.2, 1.6, 2.2), Vector3.new(side * 0.9, -12.2, 0), white, Enum.Material.Fabric)
		add(Vector3.new(2.2, 1.2, 3.2), Vector3.new(side * 0.9, -13.6, -0.5), gold, Enum.Material.Metal)
	end
	add(Vector3.new(0.25, 1.5, 1.5), CFrame.new(0, 0.4, -1.1) * CFrame.Angles(0, math.pi / 2, 0), gold, Enum.Material.Neon, cyl) -- medallion
	add(Vector3.new(3.4, 0.6, 2.2), Vector3.new(0, -3, 0), gold, Enum.Material.Metal) -- belt
	add(Vector3.new(1.4, 0.7, 0.7), CFrame.new(0, 3.5, 0) * up, Color3.fromRGB(235, 235, 245), nil, cyl) -- neck
	-- Mirror-ball head.
	local head = add(Vector3.new(4.4, 4.4, 4.4), Vector3.new(0, 6, 0), Color3.fromRGB(215, 220, 235), Enum.Material.Glass, ball)
	head.Reflectance = 0.45
	for i = 1, 10 do -- little mirror tiles catching the light
		local a, h = i * 2.4, ((i * 37) % 10) / 10 * 2.6 - 1.3
		local r = math.sqrt(2.2 * 2.2 - h * h)
		if math.sin(a) > -0.2 then -- keep them off his face
			add(Vector3.new(0.5, 0.5, 0.15), CFrame.lookAt(Vector3.new(math.cos(a) * r, 6 + h, math.sin(a) * r), Vector3.new(0, 6, 0)), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
		end
	end
	for _, side in { -1, 1 } do -- big round sunglasses
		add(Vector3.new(0.25, 1.5, 1.5), CFrame.new(side * 0.9, 6.5, -2.0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(20, 20, 30), Enum.Material.Glass, cyl)
		add(Vector3.new(0.3, 1.75, 1.75), CFrame.new(side * 0.9, 6.5, -1.92) * CFrame.Angles(0, math.pi / 2, 0), gold, Enum.Material.Metal, cyl)
	end
	add(Vector3.new(0.7, 0.2, 0.2), Vector3.new(0, 6.6, -2.1), gold, Enum.Material.Metal)
	add(Vector3.new(1.8, 0.35, 0.25), Vector3.new(0, 5.1, -2.0), Color3.fromRGB(255, 90, 170), Enum.Material.Neon) -- wide grin
	for _, side in { -1, 1 } do
		add(Vector3.new(0.35, 0.35, 0.25), CFrame.new(side * 1.0, 5.3, -1.95) * CFrame.Angles(0, 0, side * math.rad(35)), Color3.fromRGB(255, 90, 170), Enum.Material.Neon)
	end
	-- Long noodle arms on shoulder joints, with white gloves.
	local joints = {}
	for _, side in { -1, 1 } do
		local arm = add(Vector3.new(0.9, 9, 0.9), Vector3.new(side * 2.1, -1.9, 0), purple, Enum.Material.Fabric, nil, false)
		local joint = Instance.new("Weld")
		joint.Part0, joint.Part1 = root, arm
		joint.C0 = CFrame.new(side * 2.1, 2.6, 0)
		joint.C1 = CFrame.new(0, 4.5, 0) -- the top of the arm sits at the shoulder
		joint.Parent = arm
		add(Vector3.new(1.3, 0.8, 1.3), Vector3.new(side * 2.1, -5.6, 0), gold, Enum.Material.Metal, nil, arm) -- cuff
		add(Vector3.new(1.7, 1.7, 1.7), Vector3.new(side * 2.1, -6.8, 0), white, nil, ball, arm) -- glove
		joints[side] = joint
	end
	return root, joints
end

local function spawnBoss(theme)
	local info = bossInfo(theme)
	local look = theme.looks.Beetle
	local size = info.size or Bugs.BossSize
	local color = info.color or look.color
	local built, root, joints
	if info.dance then
		built, root, joints = pcall(buildBoogie)
	else
		built, root = pcall(AttackerModels.build, theme.name, info.kind or "Beetle", { name = info.name, color = color, shape = look.shape, extra = look.extra }, size)
	end
	if not built or typeof(root) ~= "Instance" then
		root = Instance.new("Part")
		root.Shape = Enum.PartType.Ball
		root.Size = Vector3.new(size, size, size)
		root.Color = color
		root.Material = Enum.Material.SmoothPlastic
	end
	root.Name = "Boss"
	game:GetService("CollectionService"):AddTag(root, "Attacker")
	root.Anchored = true
	root.CanCollide = false
	-- Stand it on the ground: find how far the model reaches below its root.
	local low = -root.Size.Y / 2
	for _, child in root:GetChildren() do
		if child:IsA("BasePart") then
			low = math.min(low, (child.Position.Y - root.Position.Y) - child.Size.Y / 2)
		end
	end
	local height = -low + (theme.name == "UFOs" and 6 or 0.2)
	if info.crown then
		pcall(crownBoss, root)
	end

	-- Health: about a minute of everyone's pets firing, so it suits any server.
	local players = Players:GetPlayers()
	local power = 0
	for _, player in players do
		for _, fighter in PetService.getFighters(player) do
			power += fighter.damage
		end
	end
	local maxHp = math.max(Bugs.BossMinHp, math.floor(power * 60 + Bugs.BossHpPerPlayer * #players))

	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromScale(26, 7)
	gui.StudsOffset = Vector3.new(0, size * 0.9, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 500
	local name = Instance.new("TextLabel")
	name.Size = UDim2.fromScale(1, 0.5)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.fromRGB(255, 80, 80)
	name.TextStrokeTransparency = 0
	name.Text = info.name:upper()
	name.Parent = gui
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 0.38)
	back.Position = UDim2.fromScale(0, 0.56)
	back.BackgroundColor3 = Color3.fromRGB(40, 10, 10)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(240, 50, 50)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local hpLabel = Instance.new("TextLabel")
	hpLabel.Size = UDim2.fromScale(1, 1)
	hpLabel.BackgroundTransparency = 1
	hpLabel.Font = Enum.Font.FredokaOne
	hpLabel.TextScaled = true
	hpLabel.TextColor3 = Color3.new(1, 1, 1)
	hpLabel.TextStrokeTransparency = 0.3
	hpLabel.ZIndex = 2
	hpLabel.Parent = back
	gui.Parent = root

	-- Anyone can run up and tap the boss, even with no pets.
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "HIT!"
	prompt.ObjectText = info.name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = size + 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		local now = os.clock()
		if now - (lastTap[player] or 0) < 0.15 then
			return
		end
		lastTap[player] = now
		hurt(Bugs.BossTapDamage, player)
	end)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 60, 60)
	light.Brightness = 3
	light.Range = 40
	light.Parent = root

	root.Parent = folder
	root.CFrame = CFrame.lookAt(ARENA + Vector3.new(8, height, 0), ARENA + Vector3.new(8, height, 8))

	local floor
	if info.dance then
		-- A glowing dance floor, disco music, and dance fever for everyone.
		floor = Instance.new("Part")
		floor.Name = "DanceFloor"
		floor.Shape = Enum.PartType.Cylinder
		floor.Anchored = true
		floor.CanCollide = false
		floor.CanQuery = false
		floor.Material = Enum.Material.Neon
		floor.Transparency = 0.55
		floor.Size = Vector3.new(0.2, 44, 44)
		floor.CFrame = CFrame.new(ARENA.X, 0.25, ARENA.Z) * CFrame.Angles(0, 0, math.pi / 2)
		floor.Parent = folder
		local music = Instance.new("Sound")
		music.Name = "Disco"
		music.SoundId = "rbxassetid://9038367768" -- "Funky Disco Beats", APM Music on Roblox (creator 7462718749), checked by name
		music.Looped = true
		music.Volume = 0.7
		music.RollOffMinDistance = 60
		music.RollOffMaxDistance = 260
		music.Parent = root
		music:Play()
		workspace:SetAttribute("DanceFever", true)
	end

	boss = {
		joints = joints,
		floor = floor,
		light = light,
		beat = 0,
		theme = theme,
		info = info,
		color = color,
		root = root,
		height = height,
		hp = maxHp,
		maxHp = maxHp,
		endsAt = os.time() + Bugs.BossSeconds,
		damage = {},
		fill = fill,
		hpLabel = hpLabel,
		angle = 0,
		stompAt = os.clock() + 5,
	}
	updateBar()
	if info.dance then
		announce("BOSS! The BOOGIE MAN is at the plaza! Get down and boogie while you battle him!", Color3.fromRGB(255, 90, 220))
	else
		announce(("BOSS! The %s is at the plaza! Everyone attack it!"):format(info.name), Color3.fromRGB(255, 60, 60))
	end
	syncAll()
end

-- The boss's stomp. A red circle on the ground warns where it will land;
-- a second later the shockwave hurts every player standing in it. Jump as it
-- lands and it misses you. Nothing is lost: a knocked-out player just
-- respawns at their garden.
local STOMP_RADIUS = 26
local STOMP_DAMAGE = 20
local function warnStomp(position)
	local disc = Instance.new("Part")
	disc.Shape = Enum.PartType.Cylinder
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.Material = Enum.Material.Neon
	disc.Color = Color3.fromRGB(255, 40, 40)
	disc.Transparency = 0.75
	disc.Size = Vector3.new(0.2, STOMP_RADIUS * 2, STOMP_RADIUS * 2)
	disc.CFrame = CFrame.new(position.X, 0.3, position.Z) * CFrame.Angles(0, 0, math.pi / 2)
	disc.Parent = folder
	TweenService:Create(disc, TweenInfo.new(1), { Transparency = 0.35 }):Play()
	Debris:AddItem(disc, 1)
end

local function stompHurt(position)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local flat = Vector3.new(root.Position.X - position.X, 0, root.Position.Z - position.Z)
			local jumping = humanoid.FloorMaterial == Enum.Material.Air
			if flat.Magnitude <= STOMP_RADIUS and not jumping then
				humanoid:TakeDamage(STOMP_DAMAGE)
			end
		end
	end
end

local function stomp(position)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 90, 60)
	ring.Transparency = 0.4
	ring.Size = Vector3.new(0.3, 6, 6)
	ring.CFrame = CFrame.new(position.X, 0.4, position.Z) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = folder
	TweenService:Create(ring, TweenInfo.new(0.9), { Size = Vector3.new(0.3, 60, 60), Transparency = 1 }):Play()
	Debris:AddItem(ring, 1)
end

local function fightTick()
	local fight = boss
	if not fight then
		return
	end
	if os.time() >= fight.endsAt then
		finish(false)
		return
	end
	local target = fight.root.Position
	for _, player in Players:GetPlayers() do
		if boss ~= fight then
			return
		end
		if nearBoss(player) then
			for _, fighter in PetService.getFighters(player) do
				if boss ~= fight then
					return
				end
				local power = fighter.power and Powers.ByName[fighter.power]
				zap(fighter.part.Position, target, power and power.color or Color3.new(1, 1, 1))
				hurt(fighter.damage * TICK, player)
			end
		end
	end
	for _, shooter in BugService.robotShooters() do
		if boss ~= fight then
			return
		end
		zap(shooter.from, target, shooter.color)
		hurt(shooter.damage * TICK, shooter.by)
	end
	if boss == fight and os.clock() >= fight.stompAt then
		fight.stompAt = os.clock() + 5
		warnStomp(target)
		task.delay(1, function()
			if boss == fight then
				stomp(target)
				stompHurt(target)
			end
		end)
	end
end

function BossService.removePlayer(player)
	lastTap[player] = nil
	if boss then
		boss.damage[player] = nil
	end
end

function BossService.start(deps, petService, bugService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	PetService = petService
	BugService = bugService

	folder = Instance.new("Folder")
	folder.Name = "Boss"
	folder.Parent = workspace

	-- The boss paces in a slow circle so it feels alive.
	local sinceTick = 0
	RunService.Heartbeat:Connect(function(dt)
		local fight = boss
		if fight and fight.info.dance then
			-- The Boogie Man does not pace: he dances. Side-steps, bounces,
			-- swings his arms up and down in turn, and spins every 8 seconds.
			fight.beat += dt
			local t = fight.beat
			local swing = math.sin(t * math.pi)
			local spin = (t % 8 < 1) and (t % 8) * math.pi * 2 or 0
			local spot = ARENA + Vector3.new(swing * 5, fight.height + math.abs(math.sin(t * math.pi * 2)) * 0.9, 0)
			fight.root.CFrame = CFrame.new(spot) * CFrame.Angles(0, math.sin(t * math.pi / 2) * 0.5 + spin, swing * 0.12)
			if fight.joints then
				fight.joints[1].C0 = CFrame.new(2.1, 2.6, 0) * CFrame.Angles(0, 0, math.rad(85 + 65 * swing))
				fight.joints[-1].C0 = CFrame.new(-2.1, 2.6, 0) * CFrame.Angles(0, 0, math.rad(-85 + 65 * swing))
			end
			local color = Color3.fromHSV((t * 0.4) % 1, 0.85, 1)
			fight.light.Color = color
			if fight.floor then
				fight.floor.Color = color
			end
		elseif fight then
			fight.angle += dt * 0.35
			local spot = ARENA + Vector3.new(math.cos(fight.angle) * 8, fight.height + math.sin(fight.angle * 6) * 0.6, math.sin(fight.angle) * 8)
			local ahead = ARENA + Vector3.new(math.cos(fight.angle + 0.3) * 8, spot.Y, math.sin(fight.angle + 0.3) * 8)
			fight.root.CFrame = CFrame.lookAt(spot, ahead)
		end
		sinceTick += dt
		if sinceTick >= TICK then
			sinceTick = 0
			local ok, err = pcall(fightTick)
			if not ok then
				warn("[Boss] fight tick failed:", err)
			end
		end
	end)

	nextTheme = POOL[rng:NextInteger(1, #POOL)]
	nextBossAt = os.time() + Bugs.BossFirstDelay
	task.spawn(function()
		local warned = false
		while true do
			task.wait(1)
			local now = os.time()
			if boss then
				continue
			end
			-- Boss days (Sundays) have a boss every half hour. On other days
			-- only the Boogie Man drops by, once an hour.
			local bossDay = BossService.isBossDay(now)
			if not bossDay then
				nextTheme = Bugs.DiscoTheme
			end
			local left = nextBossAt - now
			if left <= 60 and left > 0 and not warned then
				warned = true
				announce(("BOSS in 1 minute: the %s! Meet at the plaza!"):format(bossInfo(nextTheme).name), Color3.fromRGB(255, 120, 60))
			end
			if left <= 0 then
				warned = false
				local theme = nextTheme
				repeat
					nextTheme = POOL[rng:NextInteger(1, #POOL)]
				until nextTheme ~= theme
				nextBossAt = now + (bossDay and Bugs.BossEvery or Bugs.BoogieEvery)
				if #Players:GetPlayers() > 0 then
					local ok, err = pcall(spawnBoss, theme)
					if not ok then
						warn("[Boss] could not spawn:", err)
						boss = nil
					end
				end
			end
		end
	end)
end

return BossService
