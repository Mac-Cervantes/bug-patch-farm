-- Builds the map from code so the game runs from an empty Baseplate place.
-- Swap these parts for real models in Studio later; scripts only look up
-- the names "SeedShop", "Market" and the Plots folder.

local Mall = require(script.Parent.Mall)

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
	gui.MaxDistance = range or 40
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
-- Rancher Roy's straw hat, so it can vanish while it is lost in the Wilds.
World.royHat = {}
World.royHatOff = false
function World.setRoyHat(on)
	World.royHatOff = not on
	for _, p in World.royHat do
		p.Transparency = on and 0 or 1
	end
end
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
	label(head, vendorName, Color3.fromRGB(255, 240, 170), 2.4, 7, 1.3, 30)
end

-- A real Roblox humanoid shopkeeper. Falls back to the block figure if
-- Roblox can't build the character.
local function humanoidVendor(model, position, shirt, hatColor, vendorName, onReady)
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
		if onReady then
			onReady(rig)
		end
	end)
end

-- A market stall: counter, back wall, striped awning, sign, crates and a vendor.
-- The open front faces +Z (toward the spawn).
local function stand(name, position, color, title, actionText, vendorName, goods, promptTitle)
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
	prompt.ObjectText = promptTitle or vendorName -- says what the stall sells
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 18
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	model.PrimaryPart = counter
	model.Parent = workspace
	return prompt, model
end

-- Small things on a counter that show what a stall sells. `at` is the middle
-- of the counter top.
local function showpiece(model, size, position, color, material, shape)
	local p = part({ Name = "Showpiece", Size = size, Position = position, Color = color, Material = material or Enum.Material.SmoothPlastic, CanCollide = false })
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- A little pet (body, head, ears) for a counter display. Returns the top of its head.
local function miniPet(model, at, color)
	showpiece(model, Vector3.new(1.3, 1, 1.6), at + Vector3.new(0, 0.5, 0), color)
	showpiece(model, Vector3.new(1.1, 1.1, 1.1), at + Vector3.new(0, 1.35, 0.5), color)
	for _, x in { -0.35, 0.35 } do
		showpiece(model, Vector3.new(0.3, 0.45, 0.2), at + Vector3.new(x, 2.05, 0.5), color)
		showpiece(model, Vector3.new(0.16, 0.16, 0.1), at + Vector3.new(x * 0.7, 1.5, 1.06), Color3.fromRGB(30, 30, 30))
	end
	return at + Vector3.new(0, 1.9, 0.5)
end

-- The Boutique: a pet in a top hat, a pet in a party hat, a gift-wrapped
-- pack, and three garden skin swatches.
local function boutiqueDisplay(model, position)
	local top = position + Vector3.new(0, 3.9, 2)
	local black, gold = Color3.fromRGB(35, 35, 40), Color3.fromRGB(255, 205, 40)
	local head = miniPet(model, top + Vector3.new(-6, 0, 0), Color3.fromRGB(245, 240, 230))
	showpiece(model, Vector3.new(1.5, 0.15, 1.5), head + Vector3.new(0, 0.1, 0), black)
	showpiece(model, Vector3.new(0.95, 0.9, 0.95), head + Vector3.new(0, 0.6, 0), black)
	showpiece(model, Vector3.new(1, 0.2, 1), head + Vector3.new(0, 0.3, 0), gold)
	head = miniPet(model, top + Vector3.new(-3, 0, 0), Color3.fromRGB(255, 170, 200))
	for i = 0, 3 do -- a striped party hat, narrowing to a pom-pom
		local w = 0.9 - i * 0.22
		showpiece(model, Vector3.new(w, 0.3, w), head + Vector3.new(0, 0.2 + i * 0.3, 0), i % 2 == 0 and Color3.fromRGB(70, 150, 255) or gold)
	end
	showpiece(model, Vector3.new(0.35, 0.35, 0.35), head + Vector3.new(0, 1.45, 0), Color3.fromRGB(255, 70, 90), nil, Enum.PartType.Ball)
	-- Gift-wrapped pack.
	local box = top + Vector3.new(0, 0.8, 0)
	showpiece(model, Vector3.new(1.6, 1.6, 1.6), box, Color3.fromRGB(235, 90, 160))
	showpiece(model, Vector3.new(1.66, 1.66, 0.3), box, gold)
	showpiece(model, Vector3.new(0.3, 1.66, 1.66), box, gold)
	showpiece(model, Vector3.new(0.7, 0.4, 0.3), box + Vector3.new(0, 0.95, 0), gold)
	-- Garden skin swatches on a small rack beside the vendor's free side.
	for i, swatch in { Color3.fromRGB(255, 150, 200), Color3.fromRGB(240, 100, 40), Color3.fromRGB(90, 60, 170) } do
		local tile = showpiece(model, Vector3.new(1.3, 1.3, 0.25), top + Vector3.new(1.3 + i * 0.1, 0.75, -0.9 + i * 0.6), swatch)
		tile.CFrame = tile.CFrame * CFrame.Angles(math.rad(-15), 0, 0)
	end
end

-- Garden Decor: a mini bench, a lamp and a potted flower.
local function decorDisplay(model, position)
	local top = position + Vector3.new(0, 3.9, 2)
	local wood = Color3.fromRGB(150, 100, 55)
	local bench = top + Vector3.new(-5.5, 0, 0)
	showpiece(model, Vector3.new(2.4, 0.2, 0.9), bench + Vector3.new(0, 0.7, 0), wood, Enum.Material.Wood)
	showpiece(model, Vector3.new(2.4, 0.8, 0.2), bench + Vector3.new(0, 1.2, -0.4), wood, Enum.Material.Wood)
	for _, x in { -1, 1 } do
		showpiece(model, Vector3.new(0.2, 0.7, 0.8), bench + Vector3.new(x, 0.35, 0), Color3.fromRGB(60, 60, 65))
	end
	local lamp = top + Vector3.new(-2.5, 0, 0)
	showpiece(model, Vector3.new(0.8, 0.2, 0.8), lamp + Vector3.new(0, 0.1, 0), Color3.fromRGB(50, 50, 55))
	showpiece(model, Vector3.new(0.2, 2, 0.2), lamp + Vector3.new(0, 1.1, 0), Color3.fromRGB(50, 50, 55))
	showpiece(model, Vector3.new(0.6, 0.6, 0.6), lamp + Vector3.new(0, 2.3, 0), Color3.fromRGB(255, 225, 150), Enum.Material.Glass, Enum.PartType.Ball)
	-- A flower in a clay pot.
	local pot = top + Vector3.new(0.3, 0, 0)
	showpiece(model, Vector3.new(0.9, 0.8, 0.9), pot + Vector3.new(0, 0.4, 0), Color3.fromRGB(190, 100, 65))
	showpiece(model, Vector3.new(1.1, 0.25, 1.1), pot + Vector3.new(0, 0.9, 0), Color3.fromRGB(205, 115, 75))
	showpiece(model, Vector3.new(0.18, 1, 0.18), pot + Vector3.new(0, 1.5, 0), Color3.fromRGB(70, 150, 70))
	for _, offset in { Vector3.new(0.35, 0, 0), Vector3.new(-0.35, 0, 0), Vector3.new(0, 0.35, 0), Vector3.new(0, -0.35, 0) } do
		showpiece(model, Vector3.new(0.5, 0.5, 0.5), pot + Vector3.new(0, 2.2, 0) + offset, Color3.fromRGB(255, 120, 170), nil, Enum.PartType.Ball)
	end
	showpiece(model, Vector3.new(0.45, 0.45, 0.45), pot + Vector3.new(0, 2.2, 0.15), Color3.fromRGB(255, 215, 80), nil, Enum.PartType.Ball)
end

-- Rancher Roy: stands in the open on the plaza behind a hay-bale counter and
-- sells every egg and capsule from one menu. Faces +Z (toward the spawn).
local function rancher(position)
	local model = Instance.new("Model")
	model.Name = "PetRancher"
	local straw = Color3.fromRGB(232, 200, 105)
	local hay = Color3.fromRGB(214, 180, 80)
	local wood = Color3.fromRGB(120, 80, 40)

	local counter = part({ Name = "Counter", Size = Vector3.new(10, 2.6, 3), Position = position + Vector3.new(0, 1.3, 3), Color = hay, Material = Enum.Material.Fabric })
	counter.Parent = model
	for _, x in { -3.4, 0, 3.4 } do -- rope bands so it reads as hay bales
		part({ Size = Vector3.new(0.25, 2.7, 3.1), Position = position + Vector3.new(x, 1.3, 3), Color = Color3.fromRGB(150, 110, 50) }).Parent = model
	end
	-- Three display eggs in little nests on the counter.
	for i, color in { Color3.fromRGB(140, 220, 120), Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 200, 60) } do
		local x = -3.2 + (i - 1) * 3.2
		part({ Name = "Nest", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 2.4, 2.4), Color = Color3.fromRGB(150, 110, 50), CanCollide = false,
			CFrame = CFrame.new(position + Vector3.new(x, 2.85, 3)) * CFrame.Angles(0, 0, math.pi / 2) }).Parent = model
		part({ Name = "DisplayEgg", Shape = Enum.PartType.Ball, Size = Vector3.new(1.7, 2.2, 1.7), Position = position + Vector3.new(x, 4, 3), Color = color, CanCollide = false }).Parent = model
	end
	-- Sign on two posts behind him.
	for _, x in { -5, 5 } do
		part({ Size = Vector3.new(0.8, 11, 0.8), Position = position + Vector3.new(x, 5.5, -3), Color = wood, Material = Enum.Material.Wood }).Parent = model
	end
	local sign = part({ Name = "Sign", Size = Vector3.new(10.8, 3, 0.5), Position = position + Vector3.new(0, 10, -3), Color = Color3.fromRGB(70, 45, 25), Material = Enum.Material.Wood })
	sign.Parent = model
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.CanvasSize = Vector2.new(430, 120)
		local signText = Instance.new("TextLabel")
		signText.Size = UDim2.fromScale(1, 1)
		signText.BackgroundTransparency = 1
		signText.Font = Enum.Font.FredokaOne
		signText.TextScaled = true
		signText.TextColor3 = Color3.fromRGB(255, 235, 170)
		signText.Text = "Pets"
		signText.Parent = surface
		surface.Parent = sign
	end

	-- Red shirt, blue jeans, and a straw hat placed on his head once he loads.
	humanoidVendor(model, position + Vector3.new(0, 0.1, 0), Color3.fromRGB(200, 60, 50), straw, "Rancher Roy", function(rig)
		local head = rig:FindFirstChild("Head")
		if not head then
			return
		end
		local top = head.Position + Vector3.new(0, head.Size.Y / 2, 0)
		local flat = CFrame.Angles(0, 0, math.pi / 2) -- cylinders lie along X by default
		for _, old in World.royHat do
			old:Destroy()
		end
		table.clear(World.royHat)
		local function hat(props)
			local p = part(props)
			p.Transparency = World.royHatOff and 1 or 0
			p.Parent = model
			table.insert(World.royHat, p)
		end
		hat({ Name = "HatBrim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 3.6, 3.6), Color = straw, Material = Enum.Material.Fabric, CanCollide = false, CFrame = CFrame.new(top + Vector3.new(0, 0.05, 0)) * flat })
		hat({ Name = "HatBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.95, 1.95), Color = Color3.fromRGB(170, 50, 40), CanCollide = false, CFrame = CFrame.new(top + Vector3.new(0, 0.3, 0)) * flat })
		hat({ Name = "HatCrown", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 1.8, 1.8), Color = straw, Material = Enum.Material.Fabric, CanCollide = false, CFrame = CFrame.new(top + Vector3.new(0, 0.65, 0)) * flat })
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buy pets"
	prompt.ObjectText = "Rancher Roy"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	model.PrimaryPart = counter
	model.Parent = workspace
	return prompt
end

-- Coach Flex: the Pet Gym. A blue mat, a weight bench, dumbbells and a
-- trainer in a headband. Faces +Z (toward the spawn).
local function trainer(position)
	local model = Instance.new("Model")
	model.Name = "PetGym"
	local steel = Color3.fromRGB(70, 75, 85)
	local red = Color3.fromRGB(220, 50, 50)

	part({ Name = "Mat", Size = Vector3.new(16, 0.3, 12), Position = position + Vector3.new(0, 0.15, 0), Color = Color3.fromRGB(50, 110, 200), Material = Enum.Material.Fabric }).Parent = model
	-- The bench doubles as the counter players walk up to.
	local counter = part({ Name = "Counter", Size = Vector3.new(7, 1.6, 2.4), Position = position + Vector3.new(0, 0.8, 3), Color = red, Material = Enum.Material.Fabric })
	counter.Parent = model
	local side = CFrame.Angles(0, 0, 0) -- cylinders lie along X, which is what a barbell needs
	local function barbell(center, length, plate)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(length, 0.3, 0.3), Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal, CanCollide = false, CFrame = CFrame.new(center) * side }).Parent = model
		for _, dx in { -length / 2 + 0.3, length / 2 - 0.3 } do
			part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, plate, plate), Color = steel, Material = Enum.Material.Metal, CanCollide = false, CFrame = CFrame.new(center + Vector3.new(dx, 0, 0)) * side }).Parent = model
		end
	end
	barbell(position + Vector3.new(0, 2.5, 3), 7.5, 2.2) -- big barbell resting on the bench
	barbell(position + Vector3.new(-5.5, 0.9, 2), 2, 1.2) -- dumbbells on the mat
	barbell(position + Vector3.new(5.5, 0.9, 2), 2, 1.2)
	-- Punching bag on a frame.
	part({ Size = Vector3.new(0.6, 9, 0.6), Position = position + Vector3.new(6.5, 4.5, -3), Color = steel, Material = Enum.Material.Metal }).Parent = model
	part({ Size = Vector3.new(3, 0.6, 0.6), Position = position + Vector3.new(5.3, 8.7, -3), Color = steel, Material = Enum.Material.Metal }).Parent = model
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 1.8, 1.8), Color = red, Material = Enum.Material.Fabric, CanCollide = false, CFrame = CFrame.new(position + Vector3.new(4.2, 6.2, -3)) * CFrame.Angles(0, 0, math.pi / 2) }).Parent = model
	-- Sign on two posts.
	local wood = Color3.fromRGB(120, 80, 40)
	for _, x in { -6.5, -0.5 } do
		part({ Size = Vector3.new(0.8, 11, 0.8), Position = position + Vector3.new(x, 5.5, -4), Color = wood, Material = Enum.Material.Wood }).Parent = model
	end
	local sign = part({ Name = "Sign", Size = Vector3.new(8, 3, 0.5), Position = position + Vector3.new(-3.5, 10, -4), Color = Color3.fromRGB(70, 45, 25), Material = Enum.Material.Wood })
	sign.Parent = model
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.CanvasSize = Vector2.new(320, 120)
		local signText = Instance.new("TextLabel")
		signText.Size = UDim2.fromScale(1, 1)
		signText.BackgroundTransparency = 1
		signText.Font = Enum.Font.FredokaOne
		signText.TextScaled = true
		signText.TextColor3 = Color3.fromRGB(255, 235, 170)
		signText.Text = "Pet Gym"
		signText.Parent = surface
		surface.Parent = sign
	end

	humanoidVendor(model, position + Vector3.new(0, 0.3, -1), Color3.fromRGB(40, 40, 45), red, "Coach Flex", function(rig)
		local head = rig:FindFirstChild("Head")
		if head then -- red sweatband around the forehead
			part({ Name = "Headband", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, head.Size.X + 0.25, head.Size.Z + 0.25), Color = red, Material = Enum.Material.Fabric, CanCollide = false,
				CFrame = CFrame.new(head.Position + Vector3.new(0, head.Size.Y * 0.22, 0)) * CFrame.Angles(0, 0, math.pi / 2) }).Parent = model
		end
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Train a pet"
	prompt.ObjectText = "Coach Flex"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	model.PrimaryPart = counter
	model.Parent = workspace
	return prompt
end

-- The Department of Garden Defense: a serious little bunker run by a very
-- serious agent in a black suit, sunglasses and an earpiece. Everything for
-- defending a garden is sold here. Faces +Z (toward the spawn).
local function defenseStore(position)
	local model = Instance.new("Model")
	model.Name = "DefenseStore"
	local navy = Color3.fromRGB(35, 45, 70)
	local steel = Color3.fromRGB(120, 128, 140)
	local gold = Color3.fromRGB(235, 195, 70)
	part({ Name = "Floor", Size = Vector3.new(22, 0.2, 16), Position = position + Vector3.new(0, 0.1, 1), Color = Color3.fromRGB(150, 150, 150), Material = Enum.Material.Concrete }).Parent = model
	local counter = part({ Name = "Counter", Size = Vector3.new(14, 3.5, 3), Position = position + Vector3.new(0, 1.75, 2), Color = navy, Material = Enum.Material.Metal })
	counter.Parent = model
	part({ Name = "CounterTop", Size = Vector3.new(14.6, 0.3, 3.6), Position = position + Vector3.new(0, 3.65, 2), Color = steel, Material = Enum.Material.Metal }).Parent = model
	part({ Name = "BackWall", Size = Vector3.new(18, 11, 1), Position = position + Vector3.new(0, 5.5, -4), Color = navy, Material = Enum.Material.Concrete }).Parent = model
	for _, x in { -8.5, 8.5 } do
		part({ Size = Vector3.new(1, 11, 6), Position = position + Vector3.new(x, 5.5, -1.5), Color = navy, Material = Enum.Material.Concrete }).Parent = model
	end
	part({ Name = "Roof", Size = Vector3.new(19, 0.8, 9), Position = position + Vector3.new(0, 11.4, -0.5), Color = steel, Material = Enum.Material.Metal }).Parent = model
	-- Gold star seal on the back wall, and flashing light on the roof.
	part({ Name = "Seal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 4, 4), Color = gold, Material = Enum.Material.Metal, CanCollide = false, CFrame = CFrame.new(position + Vector3.new(0, 7, -3.4)) * CFrame.Angles(0, math.pi / 2, 0) }).Parent = model
	local beacon = part({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Position = position + Vector3.new(0, 12.4, 2), Color = Color3.fromRGB(255, 50, 50), Material = Enum.Material.Neon, CanCollide = false })
	beacon.Parent = model
	-- Crates of toy blasters on the counter.
	for i, color in { Color3.fromRGB(60, 160, 255), Color3.fromRGB(255, 200, 40), Color3.fromRGB(255, 70, 90) } do
		part({ Size = Vector3.new(1.6, 0.6, 0.8), Position = position + Vector3.new(-6 + i * 3, 4.1, 2), Color = color, CanCollide = false }).Parent = model
	end
	local sign = part({ Name = "Sign", Size = Vector3.new(18, 3, 0.5), Position = position + Vector3.new(0, 13.4, 3.6), Color = Color3.fromRGB(20, 25, 40), Material = Enum.Material.Metal })
	sign.Parent = model
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.CanvasSize = Vector2.new(720, 120)
		local signText = Instance.new("TextLabel")
		signText.Size = UDim2.fromScale(1, 1)
		signText.BackgroundTransparency = 1
		signText.Font = Enum.Font.FredokaOne
		signText.TextScaled = true
		signText.TextColor3 = gold
		signText.Text = "★ DEPARTMENT OF GARDEN DEFENSE ★"
		signText.Parent = surface
		surface.Parent = sign
	end

	local black = Color3.fromRGB(20, 20, 25)
	humanoidVendor(model, position + Vector3.new(0, 0.3, -1), black, black, "Agent Thorn", function(rig)
		for _, name in { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm" } do
			local limb = rig:FindFirstChild(name)
			if limb and limb:IsA("BasePart") then
				limb.Color = black -- black suit, sleeves and all
			end
		end
		local head = rig:FindFirstChild("Head")
		local torso = rig:FindFirstChild("UpperTorso")
		if head then
			local at = head.Position
			-- Sunglasses (he faces +Z), and an earpiece with a curly wire.
			part({ Name = "Sunglasses", Size = Vector3.new(head.Size.X * 0.95, 0.3, 0.15), Position = at + Vector3.new(0, head.Size.Y * 0.12, head.Size.Z * 0.5), Color = Color3.fromRGB(5, 5, 8), Material = Enum.Material.Glass, CanCollide = false }).Parent = model
			part({ Name = "Earpiece", Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Position = at + Vector3.new(head.Size.X * 0.52, 0, 0), Color = Color3.fromRGB(245, 245, 245), CanCollide = false }).Parent = model
			part({ Name = "Wire", Size = Vector3.new(0.08, 0.9, 0.08), Position = at + Vector3.new(head.Size.X * 0.52, -0.5, -0.1), Color = Color3.fromRGB(245, 245, 245), CanCollide = false }).Parent = model
		end
		if torso then
			-- White shirt front and a thin black tie.
			part({ Name = "Shirt", Size = Vector3.new(0.7, torso.Size.Y * 0.8, 0.06), Position = torso.Position + Vector3.new(0, 0.1, torso.Size.Z * 0.5 + 0.02), Color = Color3.fromRGB(245, 245, 245), CanCollide = false }).Parent = model
			part({ Name = "Tie", Size = Vector3.new(0.22, torso.Size.Y * 0.7, 0.06), Position = torso.Position + Vector3.new(0, 0.05, torso.Size.Z * 0.5 + 0.06), Color = black, CanCollide = false }).Parent = model
		end
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Defense gear"
	prompt.ObjectText = "Agent Thorn"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	model.PrimaryPart = counter
	model.Parent = workspace
	return prompt
end

-- Chef Crumb's food cart: a small snack cart with a striped umbrella and a
-- cheerful chef. Faces +Z (toward the spawn).
local function foodCart(position)
	local model = Instance.new("Model")
	model.Name = "FoodCart"
	local red = Color3.fromRGB(225, 55, 55)
	local white = Color3.fromRGB(250, 250, 250)
	local counter = part({ Name = "Counter", Size = Vector3.new(8, 3, 3), Position = position + Vector3.new(0, 2, 2), Color = red })
	counter.Parent = model
	part({ Name = "CounterTop", Size = Vector3.new(8.6, 0.3, 3.6), Position = position + Vector3.new(0, 3.65, 2), Color = white }).Parent = model
	for _, x in { -3, 3 } do -- wheels
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 1.8, 1.8), Position = position + Vector3.new(x, 0.9, 3.6), Color = Color3.fromRGB(40, 40, 45), CanCollide = false,
			CFrame = CFrame.new(position + Vector3.new(x, 0.9, 3.6)) * CFrame.Angles(0, math.pi / 2, 0) }).Parent = model
	end
	-- Umbrella: a pole and four striped rings.
	part({ Name = "Pole", Size = Vector3.new(0.4, 11, 0.4), Position = position + Vector3.new(-3.2, 5.5, 0.4), Color = Color3.fromRGB(200, 200, 205), Material = Enum.Material.Metal }).Parent = model
	for i, width in { 11, 8.5, 5.5, 2.5 } do
		part({ Name = "Umbrella", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, width, width), Color = i % 2 == 1 and red or white, Material = Enum.Material.Fabric, CanCollide = false,
			CFrame = CFrame.new(position + Vector3.new(-3.2, 10.4 + i * 0.45, 0.4)) * CFrame.Angles(0, 0, math.pi / 2) }).Parent = model
	end
	-- Snacks on the counter.
	for i, color in { Color3.fromRGB(255, 210, 225), Color3.fromRGB(255, 235, 70), Color3.fromRGB(230, 50, 40), Color3.fromRGB(255, 130, 200) } do
		part({ Name = "Snack", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), Position = position + Vector3.new(-3.6 + i * 1.6, 4.25, 2.4), Color = color, CanCollide = false }).Parent = model
	end
	label(counter, "🍦 SNACKS", Color3.fromRGB(255, 235, 170), 12.5, 9, 2, 30)

	humanoidVendor(model, position + Vector3.new(1.2, 0, -0.8), white, white, "Chef Crumb", function(rig)
		local head = rig:FindFirstChild("Head")
		if head then -- tall white chef's hat
			local top = head.Position + Vector3.new(0, head.Size.Y * 0.5, 0)
			part({ Name = "HatBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 1.3, 1.3), Color = white, CanCollide = false, CFrame = CFrame.new(top + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 2) }).Parent = model
			part({ Name = "HatPuff", Shape = Enum.PartType.Ball, Size = Vector3.new(1.7, 1.2, 1.7), Position = top + Vector3.new(0, 1.1, 0), Color = white, CanCollide = false }).Parent = model
		end
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Snacks"
	prompt.ObjectText = "Chef Crumb"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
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
			Size = Vector3.new(460, 2, 460),
			Position = Vector3.new(0, -1, 0),
			Color = Color3.fromRGB(100, 180, 80),
			Material = Enum.Material.Grass,
		}).Parent = workspace
	end
	if not workspace:FindFirstChildWhichIsA("SpawnLocation", true) then
		local spawn = Instance.new("SpawnLocation")
		spawn.Anchored = true
		spawn.Size = Vector3.new(8, 1, 8)
		spawn.Position = Vector3.new(0, 0.5, 36)
		spawn.Transparency = 0.5
		spawn.Neutral = true
		spawn.Parent = workspace
	end

	-- Town plaza in the middle of the map.
	part({ Name = "Plaza", Size = Vector3.new(100, 0.2, 54), Position = Vector3.new(0, 0.1, 13), Color = Color3.fromRGB(120, 116, 112), Material = Enum.Material.Cobblestone }).Parent = workspace -- dark stone, so shop lights do not glare off it
	local rgb = Color3.fromRGB
	local shopPrompt = stand("SeedShop", Vector3.new(-38, 0, 0), rgb(90, 170, 90), "Seed Shop", "Browse seeds", "Farmer Sprout",
		{ rgb(255, 140, 0), rgb(120, 220, 90), rgb(250, 220, 70), rgb(230, 50, 40), rgb(255, 120, 20) })
	local marketPrompt = stand("Market", Vector3.new(38, 0, 0), rgb(220, 160, 60), "Market", "Sell all crops", "Trader Tilly",
		{ rgb(255, 215, 0), rgb(255, 215, 0), rgb(200, 200, 210), rgb(255, 215, 0), rgb(205, 127, 50) })

	-- One rancher in the middle of the plaza sells every pet egg and capsule.
	local petPrompt = rancher(Vector3.new(-13, 0, 0))
	-- Next to him, the Pet Gym, where Coach Flex retrains a pet's Ability.
	-- (The Pet Gym is upstairs in the mall now.)
	local gymPrompt = trainer(Mall.Gym)
	-- Where the gym was: the Boutique, for packs, skins and outfits.
	local boutiquePrompt, boutique = stand("Boutique", Mall.Boutique, rgb(235, 90, 160), "👗 Skins & Pet Hats", "Open", "Stylist Starla", {}, "Skins & Pet Hats")
	pcall(boutiqueDisplay, boutique, Mall.Boutique)
	-- Upstairs, in the middle: garden furniture and decor.
	local decorPrompt, decorStore = stand("DecorStore", Mall.Decor, rgb(60, 180, 170), "🪑 Garden Decor", "Open", "Designer Dash", {}, "Garden Decor")
	pcall(decorDisplay, decorStore, Mall.Decor)

	-- Upstairs in the mall, the Department of Garden Defense: blasters,
	-- fences and robots.
	local defensePrompt = defenseStore(Mall.Defense)
	-- The food court: Chef Crumb's snack cart on the plaza.
	local foodPrompt = foodCart(Mall.FoodCart)
	-- The mall itself: upper floor, ramps, balcony and window displays.
	local ok, err = pcall(Mall.build)
	if not ok then
		warn("[World] Mall failed to build:", err)
	end

	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = workspace

	return { shopPrompt = shopPrompt, marketPrompt = marketPrompt, petPrompt = petPrompt, gymPrompt = gymPrompt, defensePrompt = defensePrompt, boutiquePrompt = boutiquePrompt, decorPrompt = decorPrompt, foodPrompt = foodPrompt, plotsFolder = plots }
end

return World
