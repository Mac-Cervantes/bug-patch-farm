-- Water blaster. Every player carries one in their hand. It sprays the
-- nearest attacker (or the boss) by itself, so fighting beside your pets is
-- just a matter of running up to the attackers. Upgrades cost Coins.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bugs = require(ReplicatedStorage.Shared.Bugs)

local BlasterService = {}

local DataService, onChanged, notify, BugService, BossService
local folder

local function tierOf(player)
	local data = DataService.get(player)
	return math.clamp(data and data.blaster or 1, 1, #Bugs.Blasters)
end

local function piece(model, size, offset, color, material, shape)
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Offset", offset)
	p.Parent = model
	return p
end

local function usingConfetti(player)
	local data = DataService.get(player)
	return data ~= nil and data.confetti == true and data.weapon == "confetti"
end

local function usingSnow(player)
	local data = DataService.get(player)
	return data ~= nil and data.weapon == "snow"
end

local PARTY = { Color3.fromRGB(255, 70, 90), Color3.fromRGB(255, 200, 40), Color3.fromRGB(70, 210, 110), Color3.fromRGB(70, 150, 255), Color3.fromRGB(200, 90, 255) }

local function putAway(player)
	local data = DataService.get(player)
	return data ~= nil and data.blasterAway == true
end

-- Builds the blaster and welds it into the character's right hand.
local function equip(player)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("WaterBlaster")
	if old then
		old:Destroy()
	end
	if putAway(player) then
		return -- empty hands
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand then
		return
	end
	local tier = tierOf(player)
	local info = Bugs.Blasters[tier]
	local model = Instance.new("Model")
	model.Name = "WaterBlaster"
	if usingSnow(player) then
		-- A snowball held ready in the hand.
		local ball = piece(model, Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, hand.Name == "Right Arm" and -1.3 or -0.5, -0.2), Color3.fromRGB(245, 250, 255), Enum.Material.Snow, Enum.PartType.Ball)
		ball.Name = "Barrel"
		ball.CFrame = hand.CFrame * ball:GetAttribute("Offset")
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hand, ball
		weld.Parent = ball
		model.PrimaryPart = ball
		model.Parent = character
		return
	end
	local grow = 1 + (tier - 1) * 0.18 -- better blasters are bigger
	-- The character faces -Z; the barrel points forward from the hand.
	local below = hand.Name == "Right Arm" and -1 or -0.2
	local base = CFrame.new(0, below, -0.5)
	local body
	if usingConfetti(player) then
		-- A chunky toy party cannon: fat striped tube that widens at the front.
		local along = CFrame.Angles(0, math.pi / 2, 0) -- lays a cylinder along the barrel
		body = piece(model, Vector3.new(1.3, 1.0, 1.0), base * along, PARTY[1], nil, Enum.PartType.Cylinder)
		piece(model, Vector3.new(0.35, 1.15, 1.15), base * CFrame.new(0, 0, -0.75) * along, PARTY[2], nil, Enum.PartType.Cylinder)
		piece(model, Vector3.new(0.35, 1.35, 1.35), base * CFrame.new(0, 0, -1.1) * along, PARTY[4], nil, Enum.PartType.Cylinder)
		piece(model, Vector3.new(0.3, 1.6, 1.6), base * CFrame.new(0, 0, -1.42) * along, PARTY[3], nil, Enum.PartType.Cylinder).Name = "Barrel"
		piece(model, Vector3.new(0.6, 0.6, 0.6), base * CFrame.new(0, 0, 0.85), PARTY[5], nil, Enum.PartType.Ball)
		piece(model, Vector3.new(0.3, 0.6, 0.35), base * CFrame.new(0, -0.7, 0.2), PARTY[2]).Name = "Grip"
	else
		body = piece(model, Vector3.new(0.5, 0.7, 1.6) * grow, base, info.color)
		piece(model, Vector3.new(0.3, 0.3, 1.0) * grow, base * CFrame.new(0, 0.1 * grow, -1.2 * grow), Color3.fromRGB(245, 245, 245)).Name = "Barrel"
		piece(model, Vector3.new(0.75, 0.75, 0.75) * grow, base * CFrame.new(0, 0.6 * grow, 0.3 * grow), Color3.fromRGB(120, 210, 255), Enum.Material.Glass, Enum.PartType.Ball).Name = "Tank"
		piece(model, Vector3.new(0.3, 0.6, 0.35) * grow, base * CFrame.new(0, -0.55 * grow, 0.4 * grow), Color3.fromRGB(255, 220, 60)).Name = "Grip"
	end
	body.Name = "Body"
	for _, p in model:GetChildren() do
		p.CFrame = hand.CFrame * p:GetAttribute("Offset")
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hand, p
		weld.Parent = p
	end
	model.PrimaryPart = body
	model.Parent = character
end

local function stream(from, to, color)
	local distance = (to - from).Magnitude
	local water = Instance.new("Part")
	water.Anchored = true
	water.CanCollide = false
	water.CanQuery = false
	water.Material = Enum.Material.Neon
	water.Color = Color3.fromRGB(110, 200, 255)
	water.Transparency = 0.25
	water.Size = Vector3.new(0.35, 0.35, distance)
	water.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	water.Parent = folder
	Debris:AddItem(water, 0.2)
	local splash = Instance.new("Part")
	splash.Anchored = true
	splash.CanCollide = false
	splash.CanQuery = false
	splash.Shape = Enum.PartType.Ball
	splash.Material = Enum.Material.Neon
	splash.Color = color
	splash.Transparency = 0.4
	splash.Size = Vector3.new(1.8, 1.8, 1.8)
	splash.Position = to
	splash.Parent = folder
	Debris:AddItem(splash, 0.2)
end

-- A big burst of confetti from `from` towards `to`, with a pop.
local function burst(from, to)
	local muzzle = Instance.new("Part")
	muzzle.Anchored = true
	muzzle.CanCollide = false
	muzzle.CanQuery = false
	muzzle.Transparency = 1
	muzzle.Size = Vector3.new(1, 1, 1)
	muzzle.CFrame = CFrame.lookAt(from, to)
	muzzle.Parent = folder
	for _, color in PARTY do
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Color = ColorSequence.new(color)
		e.Size = NumberSequence.new(0.45)
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Speed = NumberRange.new(22, 38)
		e.SpreadAngle = Vector2.new(38, 38)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-360, 360)
		e.Acceleration = Vector3.new(0, -30, 0)
		e.Drag = 2
		e.LightEmission = 0.3
		e.EmissionDirection = Enum.NormalId.Front
		e.Parent = muzzle
		e:Emit(14)
	end
	local pop = Instance.new("Sound")
	pop.SoundId = "rbxassetid://15675055424" -- Roblox_UI_Cute_Pop (Roblox), checked for the Audio script
	pop.Volume = 1.5
	pop.PlaybackSpeed = 0.7
	pop.RollOffMaxDistance = 120
	pop.Parent = muzzle
	pop:Play()
	Debris:AddItem(muzzle, 1.5)
end

-- A snowball flies from `from` to `to` and bursts into a puff of snow.
local function snowball(from, to)
	local ball = Instance.new("Part")
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Snow
	ball.Color = Color3.fromRGB(245, 250, 255)
	ball.Size = Vector3.new(1.1, 1.1, 1.1)
	ball.Position = from
	ball.Parent = folder
	local flight = math.clamp((to - from).Magnitude / 70, 0.12, 0.6)
	TweenService:Create(ball, TweenInfo.new(flight, Enum.EasingStyle.Linear), { Position = to }):Play()
	task.delay(flight, function()
		ball.Transparency = 1
		local puff = Instance.new("ParticleEmitter")
		puff.Enabled = false
		puff.Color = ColorSequence.new(Color3.new(1, 1, 1))
		puff.Size = NumberSequence.new(0.5)
		puff.Lifetime = NumberRange.new(0.3, 0.6)
		puff.Speed = NumberRange.new(6, 14)
		puff.SpreadAngle = Vector2.new(180, 180)
		puff.Acceleration = Vector3.new(0, -20, 0)
		puff.Parent = ball
		puff:Emit(16)
	end)
	Debris:AddItem(ball, flight + 0.8)
end

-- The throw: the right arm winds up over the shoulder and swings forward.
-- Done by turning the shoulder joint, so it needs no animation asset.
local restPose = setmetatable({}, { __mode = "k" }) -- [Motor6D] = its normal C0
local function throwArm(character)
	local arm = character:FindFirstChild("RightUpperArm")
	local shoulder = arm and arm:FindFirstChild("RightShoulder")
	if not shoulder then
		local torso = character:FindFirstChild("Torso") -- older blocky avatars
		shoulder = torso and torso:FindFirstChild("Right Shoulder")
		if not shoulder then
			return
		end
	end
	local rest = restPose[shoulder] or shoulder.C0
	restPose[shoulder] = rest
	local turn = arm and CFrame.Angles(math.rad(170), 0, 0) or CFrame.Angles(0, 0, math.rad(170))
	shoulder.C0 = rest * turn -- wound up
	TweenService:Create(shoulder, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { C0 = rest }):Play()
end

local lastBurst = {} -- [Player] = os.clock() of the last confetti shot
local lastThrow = {} -- [Player] = os.clock() of the last snowball

local function fire(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or not DataService.get(player) or putAway(player) then
		return
	end
	if usingConfetti(player) then
		local c = Bugs.Confetti
		if os.clock() - (lastBurst[player] or 0) < c.reload then
			return
		end
		local hits = BugService.blastMany(player, root.Position, c.range, c.damage, c.targets)
		if #hits == 0 and BossService then
			local bossHit = BossService.blast(player, root.Position, c.range, c.damage * 2)
			if bossHit then
				table.insert(hits, bossHit)
			end
		end
		if #hits > 0 then
			lastBurst[player] = os.clock()
			local blaster = character:FindFirstChild("WaterBlaster")
			local barrel = blaster and blaster:FindFirstChild("Barrel")
			burst(barrel and barrel.Position or root.Position, hits[1])
		end
		return
	end
	if usingSnow(player) then
		local s = Bugs.Snowball
		if os.clock() - (lastThrow[player] or 0) < s.reload then
			return
		end
		local hit = BugService.blast(player, root.Position, s.range, s.damage)
		if not hit and BossService then
			hit = BossService.blast(player, root.Position, s.range, s.damage)
		end
		if hit then
			lastThrow[player] = os.clock()
			throwArm(character)
			snowball(root.Position + Vector3.new(0, 2, 0), hit)
		end
		return
	end
	local info = Bugs.Blasters[tierOf(player)]
	local hit = BugService.blast(player, root.Position, info.range, info.damage)
	if not hit and BossService then
		hit = BossService.blast(player, root.Position, info.range, info.damage)
	end
	if hit then
		local blaster = character:FindFirstChild("WaterBlaster")
		local barrel = blaster and blaster:FindFirstChild("Barrel")
		stream(barrel and barrel.Position or root.Position, hit, info.color)
	end
end

function BlasterService.upgrade(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local nextInfo = Bugs.Blasters[tierOf(player) + 1]
	if not nextInfo then
		return
	end
	if data.coins < nextInfo.cost then
		notify(player, ("The %s costs %d Coins."):format(nextInfo.name, nextInfo.cost), Color3.fromRGB(255, 120, 120))
		return
	end
	data.coins -= nextInfo.cost
	data.blaster = tierOf(player) + 1
	equip(player)
	notify(player, ("%s unlocked! It hits harder and reaches further."):format(nextInfo.name), Color3.fromRGB(110, 200, 255), true)
	onChanged(player)
end

-- The Shop's Confetti Blaster button: buys it once with Coins, and after
-- that switches between it and the water blaster.
function BlasterService.confetti(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if not data.confetti then
		local c = Bugs.Confetti
		if data.coins < c.cost then
			notify(player, ("The %s costs %d Coins."):format(c.name, c.cost), Color3.fromRGB(255, 120, 120))
			return
		end
		data.coins -= c.cost
		data.confetti = true
		data.weapon = "confetti"
		notify(player, "Confetti Blaster unlocked! Get close to attackers and POP!", Color3.fromRGB(255, 200, 40), true)
	else
		data.weapon = data.weapon == "confetti" and "water" or "confetti"
	end
	equip(player)
	onChanged(player)
end

-- Bought with Robux: the same blaster as the Coin one.
function BlasterService.grantConfetti(player)
	local data = DataService.get(player)
	if not data then
		error("no data")
	end
	data.confetti = true
	data.weapon = "confetti"
	equip(player)
	notify(player, "Confetti Blaster unlocked! Get close to attackers and POP!", Color3.fromRGB(255, 200, 40), true)
	onChanged(player)
end

-- The weapon hotbar: "none" (empty hands), "water", "confetti" or "snow".
function BlasterService.select(player, which)
	local data = DataService.get(player)
	if not data then
		return
	end
	if which == "none" then
		data.blasterAway = true
	elseif which == "water" or which == "snow" or (which == "confetti" and data.confetti == true) then
		data.blasterAway = nil
		data.weapon = which
	else
		return
	end
	equip(player)
	onChanged(player)
end

-- For fun: with snowballs out and nothing to fight, a tap throws one
-- straight ahead. It is only a picture: it never hurts, pushes or slows anyone.
function BlasterService.throwForFun(player, targetId)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or putAway(player) or not usingSnow(player) then
		return
	end
	if os.clock() - (lastThrow[player] or 0) < 0.6 then
		return
	end
	lastThrow[player] = os.clock()
	local from = root.Position + Vector3.new(0, 2, 0)
	local to = from + root.CFrame.LookVector * 45 + Vector3.new(0, -3, 0)
	-- Aimed at another player (the crosshair locked onto them): it lands on
	-- them with a puff of snow and does nothing else.
	local target = typeof(targetId) == "number" and Players:GetPlayerByUserId(targetId) or nil
	local targetRoot = target and target ~= player and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if targetRoot and (targetRoot.Position - root.Position).Magnitude <= Bugs.Snowball.range + 8 then
		to = targetRoot.Position + Vector3.new(0, 1, 0)
	end
	throwArm(character)
	snowball(from, to)
end

function BlasterService.removePlayer(player)
	lastBurst[player] = nil
	lastThrow[player] = nil
end

function BlasterService.view(player)
	local tier = tierOf(player)
	local info, nextInfo = Bugs.Blasters[tier], Bugs.Blasters[tier + 1]
	return {
		tier = tier,
		confettiOwned = DataService.get(player) ~= nil and DataService.get(player).confetti == true,
		confettiOn = usingConfetti(player),
		weapon = putAway(player) and "none" or usingSnow(player) and "snow" or usingConfetti(player) and "confetti" or "water",
		range = usingSnow(player) and Bugs.Snowball.range or usingConfetti(player) and Bugs.Confetti.range or info.range,
		name = info.name,
		damage = info.damage,
		nextName = nextInfo and nextInfo.name or nil,
		nextCost = nextInfo and nextInfo.cost or nil,
		nextDamage = nextInfo and nextInfo.damage or nil,
	}
end

function BlasterService.addPlayer(player)
	local data = DataService.get(player)
	if data and data.starterBought then
		data.confetti = true -- the Starter Pack includes the Confetti Blaster, also for earlier buyers
	end
	player.CharacterAppearanceLoaded:Connect(function()
		equip(player)
	end)
	player.CharacterAdded:Connect(function()
		task.wait(1.5) -- in case the appearance signal never comes
		if player.Character and not player.Character:FindFirstChild("WaterBlaster") then
			equip(player)
		end
	end)
	if player.Character then
		equip(player)
	end
end

function BlasterService.start(deps, bugService, bossService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	BugService = bugService
	BossService = bossService
	folder = Instance.new("Folder")
	folder.Name = "Water"
	folder.Parent = workspace
	task.spawn(function()
		while true do
			task.wait(Bugs.BlasterTick)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(fire, player)
				if not ok then
					warn("[BlasterService]", err)
				end
			end
		end
	end)
end

return BlasterService
