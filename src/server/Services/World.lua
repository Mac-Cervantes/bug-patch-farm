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

local function stand(name, position, color, title, actionText)
	local model = Instance.new("Model")
	model.Name = name
	local counter = part({
		Name = "Counter",
		Size = Vector3.new(14, 4, 6),
		Position = position + Vector3.new(0, 2, 0),
		Color = color,
		Material = Enum.Material.Wood,
	})
	counter.Parent = model
	local roof = part({
		Name = "Roof",
		Size = Vector3.new(16, 1, 8),
		Position = position + Vector3.new(0, 10, 0),
		Color = Color3.fromRGB(240, 240, 240),
	})
	roof.Parent = model
	for _, x in { -7, 7 } do
		part({
			Size = Vector3.new(1, 6, 1),
			Position = position + Vector3.new(x, 7, 0),
			Color = Color3.fromRGB(120, 80, 40),
			Material = Enum.Material.Wood,
		}).Parent = model
	end
	label(roof, title, Color3.new(1, 1, 1), 3, 14, 3.5, 200)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = title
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
		spawn.Position = Vector3.new(0, 0.5, 20)
		spawn.Transparency = 0.5
		spawn.Neutral = true
		spawn.Parent = workspace
	end

	local shopPrompt = stand("SeedShop", Vector3.new(-18, 0, 0), Color3.fromRGB(90, 170, 90), "Seed Shop", "Browse seeds")
	local marketPrompt = stand("Market", Vector3.new(18, 0, 0), Color3.fromRGB(220, 160, 60), "Market", "Sell all crops")

	-- Egg pedestals, one per egg in Pets.Eggs.
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Pets = require(Shared.Pets)
	local Powers = require(Shared.Powers)
	local eggPrompts = {}
	local eggsModel = Instance.new("Model")
	eggsModel.Name = "Eggs"
	local openables = {}
	for _, egg in Pets.Eggs do
		table.insert(openables, { item = egg, z = -28 })
	end
	for _, c in Powers.Capsules do
		table.insert(openables, { item = c, z = -50, capsule = true })
	end
	local rowCounts = {}
	for _, o in openables do
		rowCounts[o.z] = (rowCounts[o.z] or 0) + 1
	end
	local rowIndex = {}
	for _, o in openables do
		rowIndex[o.z] = (rowIndex[o.z] or 0) + 1
		local egg = o.item
		local x = (rowIndex[o.z] - (rowCounts[o.z] + 1) / 2) * 13
		local pedestal = part({
			Name = egg.name,
			Size = Vector3.new(6, 3, 6),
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
		label(eggPart, egg.name .. "\n" .. cost, Color3.new(1, 1, 1), 4.5, 10, 3, 70)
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

	return { shopPrompt = shopPrompt, marketPrompt = marketPrompt, plotsFolder = plots, eggPrompts = eggPrompts }
end

return World
