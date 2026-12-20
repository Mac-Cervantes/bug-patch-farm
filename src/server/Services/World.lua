-- Builds the map from code so the game runs from an empty Baseplate place.
-- Swap these parts for real models in Studio later; scripts only look up
-- the names "SeedShop", "Market" and the Plots folder.

local World = {}

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	return p
end

-- Signs are sized in studs (not pixels), so they shrink with distance and
-- never pile up on screen. width/tall are studs; range is how far they show.
local function label(parent, text, color, height, width, tall, range)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width or 12, tall or 3)
	gui.StudsOffset = Vector3.new(0, height or 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = range or 150
	-- Stop growing when the camera gets close, so a sign never fills the screen.
	gui.DistanceLowerLimit = 18
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.3
	t.Text = text
	t.Parent = gui
	gui.Parent = parent
	return gui
end
World.label = label
World.part = part

-- A blocky shopkeeper built from parts (swap for a real character model later).
local function vendor(model, position, shirt, hatColor, vendorName)
	local skin = Color3.fromRGB(255, 205, 150)
	local function piece(size, offset, color, shape)
		local p = part({ Size = size, Position = position + offset, Color = color, CanCollide = false })
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	piece(Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), Color3.fromRGB(60, 70, 120)) -- legs
	piece(Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), Color3.fromRGB(60, 70, 120))
	piece(Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt) -- torso
	piece(Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), skin) -- arms
	piece(Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), skin)
	piece(Vector3.new(2.2, 0.6, 0.3), Vector3.new(0, 2.6, 0.55), Color3.fromRGB(240, 240, 230)) -- apron
	local head = piece(Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 4.8, 0), skin, Enum.PartType.Ball)
	piece(Vector3.new(0.25, 0.25, 0.1), Vector3.new(-0.35, 4.95, 0.75), Color3.fromRGB(30, 30, 30)) -- eyes
	piece(Vector3.new(0.25, 0.25, 0.1), Vector3.new(0.35, 4.95, 0.75), Color3.fromRGB(30, 30, 30))
	piece(Vector3.new(0.7, 0.15, 0.1), Vector3.new(0, 4.5, 0.75), Color3.fromRGB(150, 60, 60)) -- smile
	piece(Vector3.new(2.8, 0.25, 2.8), Vector3.new(0, 5.55, 0), hatColor) -- hat brim
	piece(Vector3.new(1.5, 0.8, 1.5), Vector3.new(0, 6, 0), hatColor) -- hat top
	label(head, vendorName, Color3.fromRGB(255, 240, 170), 2.4, 7, 1.3, 60)
end

-- A real Roblox humanoid shopkeeper. Falls back to the block figure if
-- Roblox can't build the character.
local function humanoidVendor(model, position, shirt, hatColor, vendorName)
	task.spawn(function()
		local ok, rig = pcall(function()
			local description = Instance.new("HumanoidDescription")
			local skin = Color3.fromRGB(255, 205, 150)
			description.HeadColor = skin
			description.LeftArmColor = skin
			description.RightArmColor = skin
			description.TorsoColor = shirt
			description.LeftLegColor = Color3.fromRGB(60, 70, 120)
			description.RightLegColor = Color3.fromRGB(60, 70, 120)
			return game:GetService("Players"):CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if not ok or not rig then
			warn("[World] Humanoid shopkeeper failed, using block figure:", rig)
			vendor(model, position, shirt, hatColor, vendorName)
			return
		end
		rig.Name = vendorName
		local humanoid = rig:FindFirstChildOfClass("Humanoid")
		local root = rig:FindFirstChild("HumanoidRootPart")
		if humanoid then
			humanoid.DisplayName = vendorName
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
			humanoid.NameDisplayDistance = 80
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		if root then
			root.Anchored = true
		end
		-- Face the open front of the stall (+Z).
		rig:PivotTo(CFrame.new(position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.pi, 0))
		rig.Parent = model
	end)
end

-- A market stall: counter, back wall, striped awning, sign, crates and a vendor.
-- The open front faces +Z (toward the spawn).
local function stand(name, position, color, title, actionText, vendorName, goods)
	local model = Instance.new("Model")
	model.Name = name
	local wood = Color3.fromRGB(120, 80, 40)
	local counter = part({
		Name = "Counter",
		Size = Vector3.new(16, 3.5, 3),
		Position = position + Vector3.new(0, 1.75, 2),
		Color = wood,
		Material = Enum.Material.WoodPlanks,
	})
	counter.Parent = model
	part({ Name = "CounterTop", Size = Vector3.new(16.6, 0.4, 3.6), Position = position + Vector3.new(0, 3.7, 2), Color = color }).Parent = model
	part({ Name = "Floor", Size = Vector3.new(18, 0.3, 10), Position = position + Vector3.new(0, 0.15, -1), Color = Color3.fromRGB(190, 170, 140), Material = Enum.Material.WoodPlanks }).Parent = model
	part({ Name = "BackWall", Size = Vector3.new(18, 10, 1), Position = position + Vector3.new(0, 5, -5.5), Color = wood, Material = Enum.Material.WoodPlanks }).Parent = model
	for _, x in { -8.5, 8.5 } do
		part({ Size = Vector3.new(1, 10, 1), Position = position + Vector3.new(x, 5, 3), Color = wood, Material = Enum.Material.Wood }).Parent = model
		part({ Size = Vector3.new(1, 10, 8), Position = position + Vector3.new(x, 5, -1.5), Color = wood, Material = Enum.Material.WoodPlanks, Transparency = 0 }).Parent = model
	end
	-- Striped awning, tilted down toward the front.
	for i = 0, 8 do
		local stripe = part({
			Name = "Awning",
			Size = Vector3.new(2, 0.4, 12),
			Color = i % 2 == 0 and color or Color3.fromRGB(245, 245, 245),
			Material = Enum.Material.Fabric,
		})
		stripe.CFrame = CFrame.new(position + Vector3.new(-8 + i * 2, 10.6, 0)) * CFrame.Angles(math.rad(12), 0, 0)
		stripe.Parent = model
	end
	-- Sign board above the awning.
	local sign = part({ Name = "Sign", Size = Vector3.new(12, 3, 0.5), Position = position + Vector3.new(0, 13.5, 2), Color = Color3.fromRGB(70, 45, 25), Material = Enum.Material.Wood })
	sign.Parent = model
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do -- readable from both sides
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.CanvasSize = Vector2.new(480, 120)
		local signText = Instance.new("TextLabel")
		signText.Size = UDim2.fromScale(1, 1)
		signText.BackgroundTransparency = 1
		signText.Font = Enum.Font.FredokaOne
		signText.TextScaled = true
		signText.TextColor3 = Color3.fromRGB(255, 235, 170)
		signText.Text = title
		signText.Parent = surface
		surface.Parent = sign
	end
	-- Crates of goods on the counter and beside the stall.
	for i, goodColor in goods do
		if i > 3 then
			break -- keep the vendor's side of the counter clear
		end
		local x = -6 + (i - 1) * 3
		part({ Name = "Crate", Size = Vector3.new(2.4, 1, 2), Position = position + Vector3.new(x, 4.4, 2), Color = Color3.fromRGB(160, 115, 65), Material = Enum.Material.WoodPlanks }).Parent = model
		for dx = -1, 1 do
			part({ Name = "Good", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), Position = position + Vector3.new(x + dx * 0.7, 5.2, 2), Color = goodColor, CanCollide = false }).Parent = model
		end
	end
	humanoidVendor(model, position + Vector3.new(4.5, 0.3, -1), color, Color3.fromRGB(230, 200, 120), vendorName)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = vendorName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	model.PrimaryPart = counter
	model.Parent = workspace
	return prompt
end

function World.build()
	if not workspace:FindFirstChild("FarmGround") then
		part({
			Name = "FarmGround",
			Size = Vector3.new(400, 2, 400),
			Position = Vector3.new(0, -1, 0),
			Color = Color3.fromRGB(100, 180, 80),
			Material = Enum.Material.Grass,
		}).Parent = workspace
	end
	if not workspace:FindFirstChildWhichIsA("SpawnLocation", true) then
		local spawn = Instance.new("SpawnLocation")
		spawn.Anchored = true
		spawn.Size = Vector3.new(8, 1, 8)
		spawn.Position = Vector3.new(0, 0.5, 58)
		spawn.Transparency = 0.5
		spawn.Neutral = true
		spawn.Parent = workspace
	end

	-- Town plaza in the middle of the map.
	part({ Name = "Plaza", Size = Vector3.new(80, 0.2, 64), Position = Vector3.new(0, 0.1, 22), Color = Color3.fromRGB(170, 165, 155), Material = Enum.Material.Cobblestone }).Parent = workspace
	local rgb = Color3.fromRGB
	local shopPrompt = stand("SeedShop", Vector3.new(-25, 0, 0), rgb(90, 170, 90), "Seed Shop", "Browse seeds", "Farmer Sprout",
		{ rgb(255, 140, 0), rgb(120, 220, 90), rgb(250, 220, 70), rgb(230, 50, 40), rgb(255, 120, 20) })
	local marketPrompt = stand("Market", Vector3.new(25, 0, 0), rgb(220, 160, 60), "Market", "Sell all crops", "Trader Tilly",
		{ rgb(255, 215, 0), rgb(255, 215, 0), rgb(200, 200, 210), rgb(255, 215, 0), rgb(205, 127, 50) })

	-- The Pet Shop sits in the middle, between the Seed Shop and the Market.
	local petPrompt = stand("PetShop", Vector3.new(0, 0, 0), rgb(170, 90, 220), "Pet Shop", "Hatch a pet", "Keeper Pip",
		{ rgb(140, 220, 120), rgb(120, 200, 255), rgb(255, 200, 60) })

	-- Eggs and capsules line both sides of the aisle leading up to the Pet Shop.
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Pets = require(Shared.Pets)
	local Powers = require(Shared.Powers)
	local eggPrompts = {}
	local eggsModel = Instance.new("Model")
	eggsModel.Name = "Eggs"
	local openables = {}
	for _, egg in Pets.Eggs do
		table.insert(openables, { item = egg })
	end
	for _, c in Powers.Capsules do
		table.insert(openables, { item = c, capsule = true })
	end
	for i, o in openables do
		local egg = o.item
		-- Cheapest eggs are nearest the shop counter; odd ones left, even ones right.
		local x = (i % 2 == 1) and -9 or 9
		local z = 13 + ((i - 1) // 2) * 7
		o.z = z
		local pedestal = part({
			Name = egg.name,
			Size = Vector3.new(5, 3, 5),
			Position = Vector3.new(x, 1.5, o.z),
			Color = Color3.fromRGB(230, 225, 210),
			Material = Enum.Material.Marble,
		})
		pedestal.Parent = eggsModel
		local eggPart = part({
			Name = "Egg",
			Shape = o.capsule and Enum.PartType.Cylinder or Enum.PartType.Ball,
			Size = o.capsule and Vector3.new(4, 3, 3) or Vector3.new(4, 5, 4),
			Position = Vector3.new(x, 5.5, o.z),
			Color = egg.color,
			Material = o.capsule and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		eggPart.Parent = eggsModel
		local cost = egg.currency == "Coins" and (egg.cost .. " Coins") or (egg.cost .. " Bug Shells")
		label(eggPart, egg.name .. "\n" .. cost, Color3.new(1, 1, 1), 4.2, 6.5, 2, 32)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = o.capsule and "See odds and open" or "See odds and hatch"
		prompt.ObjectText = egg.name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = pedestal
		eggPrompts[egg.name] = prompt
	end
	eggsModel.Parent = workspace

	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = workspace

	return { shopPrompt = shopPrompt, marketPrompt = marketPrompt, petPrompt = petPrompt, plotsFolder = plots, eggPrompts = eggPrompts }
end

return World
