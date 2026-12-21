-- Mystery Merchant. A hooded trader turns up in the plaza now and then for a
-- couple of minutes, with a server-wide alert, selling one rare seed.
-- Coins only: nothing here can be bought with Robux.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Seeds = require(ReplicatedStorage.Shared.Seeds)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local MerchantService = {}

local DataService, onChanged, notify, announce
local rng = Random.new()
local SPOT = Vector3.new(-24, 0.2, 26)
local RARE = { Epic = 60, Legendary = 32, Mythic = 8 } -- how often each rarity is offered

local function coinText(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function part(model, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = model
	return p
end

local function pickSeed()
	local roll = rng:NextNumber() * 100
	local rarity = roll < RARE.Epic and "Epic" or (roll < RARE.Epic + RARE.Legendary and "Legendary" or "Mythic")
	local options = {}
	for _, name in Seeds.Order do
		if Seeds.ByName[name].rarity == rarity and not Seeds.ByName[name].wildOnly then
			table.insert(options, name)
		end
	end
	if #options == 0 then
		return nil
	end
	return options[rng:NextInteger(1, #options)]
end

local function visit()
	local seedName = pickSeed()
	local info = seedName and Seeds.ByName[seedName]
	if not info then
		return
	end
	local color = Seeds.RarityColors[info.rarity] or Color3.new(1, 1, 1)
	local robe = Color3.fromRGB(60, 35, 95)
	local model = Instance.new("Model")
	model.Name = "MysteryMerchant"
	-- A hooded figure: wide robe, shadowed face with glowing eyes, pointed hood.
	part(model, { Name = "Robe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.2, 3.4, 3.4), CFrame = CFrame.new(SPOT + Vector3.new(0, 2.1, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = robe, Material = Enum.Material.Fabric })
	part(model, { Name = "Shoulders", Shape = Enum.PartType.Ball, Size = Vector3.new(3.6, 2.2, 3.6), Position = SPOT + Vector3.new(0, 4.3, 0), Color = robe, Material = Enum.Material.Fabric })
	local head = part(model, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(2.3, 2.3, 2.3), Position = SPOT + Vector3.new(0, 5.8, 0), Color = Color3.fromRGB(15, 10, 25) })
	part(model, { Name = "Hood", Shape = Enum.PartType.Ball, Size = Vector3.new(2.9, 2.9, 2.9), Position = SPOT + Vector3.new(0, 6, -0.35), Color = robe, Material = Enum.Material.Fabric })
	for _, side in { -1, 1 } do
		part(model, { Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.35, 0.35, 0.35), Position = SPOT + Vector3.new(side * 0.45, 5.9, 1.05), Color = color, Material = Enum.Material.Neon })
	end
	-- The seed on offer floats in front of them, glowing.
	local orb = part(model, { Name = "Seed", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Position = SPOT + Vector3.new(0, 3.4, 3), Color = info.color, Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 3
	light.Range = 18
	light.Parent = orb
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = color
	sparkles.Parent = orb

	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromScale(14, 3.2)
	sign.StudsOffset = Vector3.new(0, 3.4, 0)
	sign.MaxDistance = 40
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = color
	text.TextStrokeTransparency = 0
	text.Parent = sign
	sign.Parent = head

	local bought = {}
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = ("Buy for %s Coins"):format(coinText(info.cost))
	prompt.ObjectText = ("%s seed (%s)"):format(seedName, info.rarity)
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = orb
	prompt.Triggered:Connect(function(player)
		local data = DataService.get(player)
		if not data then
			return
		end
		if (bought[player] or 0) >= GameConfig.MerchantLimit then
			notify(player, "The merchant has no more for you this visit.")
			return
		end
		if data.coins < info.cost then
			notify(player, ("You need %s Coins for the %s seed."):format(coinText(info.cost), seedName), Color3.fromRGB(255, 120, 120))
			return
		end
		data.coins -= info.cost
		data.seeds[seedName] = (data.seeds[seedName] or 0) + 1
		bought[player] = (bought[player] or 0) + 1
		notify(player, ("You bought a %s %s seed!"):format(info.rarity, seedName), color, true)
		onChanged(player)
	end)

	model.Parent = workspace
	announce(("MYSTERY MERCHANT is at the plaza for %d minutes with a %s %s seed!"):format(GameConfig.MerchantSeconds // 60, info.rarity, seedName), color)
	local leaveAt = os.time() + GameConfig.MerchantSeconds
	while os.time() < leaveAt do
		local left = leaveAt - os.time()
		text.Text = ("MYSTERY MERCHANT\n%s seed  %d:%02d"):format(seedName, left // 60, left % 60)
		task.wait(1)
	end
	model:Destroy()
	announce("The Mystery Merchant vanished. Watch for the next visit!", Color3.fromRGB(200, 180, 255))
end

function MerchantService.start(deps)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	task.spawn(function()
		task.wait(GameConfig.MerchantFirstDelay)
		while true do
			if #Players:GetPlayers() > 0 then
				local ok, err = pcall(visit)
				if not ok then
					warn("[Merchant] visit failed:", err)
					local stuck = workspace:FindFirstChild("MysteryMerchant")
					if stuck then
						stuck:Destroy()
					end
				end
			end
			task.wait(rng:NextInteger(GameConfig.MerchantGapMin, GameConfig.MerchantGapMax))
		end
	end)
end

return MerchantService
