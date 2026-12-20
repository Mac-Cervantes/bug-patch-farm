-- Water blaster. Every player carries one in their hand. It sprays the
-- nearest attacker (or the boss) by itself, so fighting beside your pets is
-- just a matter of running up to the attackers. Upgrades cost Coins.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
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
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand then
		return
	end
	local tier = tierOf(player)
	local info = Bugs.Blasters[tier]
	local model = Instance.new("Model")
	model.Name = "WaterBlaster"
	local grow = 1 + (tier - 1) * 0.18 -- better blasters are bigger
	-- The character faces -Z; the barrel points forward from the hand.
	local below = hand.Name == "Right Arm" and -1 or -0.2
	local base = CFrame.new(0, below, -0.5)
	local body = piece(model, Vector3.new(0.5, 0.7, 1.6) * grow, base, info.color)
	body.Name = "Body"
	piece(model, Vector3.new(0.3, 0.3, 1.0) * grow, base * CFrame.new(0, 0.1 * grow, -1.2 * grow), Color3.fromRGB(245, 245, 245)).Name = "Barrel"
	piece(model, Vector3.new(0.75, 0.75, 0.75) * grow, base * CFrame.new(0, 0.6 * grow, 0.3 * grow), Color3.fromRGB(120, 210, 255), Enum.Material.Glass, Enum.PartType.Ball).Name = "Tank"
	piece(model, Vector3.new(0.3, 0.6, 0.35) * grow, base * CFrame.new(0, -0.55 * grow, 0.4 * grow), Color3.fromRGB(255, 220, 60)).Name = "Grip"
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

local function fire(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or not DataService.get(player) then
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

function BlasterService.view(player)
	local tier = tierOf(player)
	local info, nextInfo = Bugs.Blasters[tier], Bugs.Blasters[tier + 1]
	return {
		tier = tier,
		name = info.name,
		damage = info.damage,
		nextName = nextInfo and nextInfo.name or nil,
		nextCost = nextInfo and nextInfo.cost or nil,
		nextDamage = nextInfo and nextInfo.damage or nil,
	}
end

function BlasterService.addPlayer(player)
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
