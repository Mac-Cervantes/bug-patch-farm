-- Turns the plaza into a small two-floor mall. The ground-floor stalls stay
-- where they were; this adds the upper floor above them, two wide ramps at
-- the front corners, a glass balcony rail, and glass window displays that
-- show each shop's items one at a time on a slowly turning pedestal.
-- The displays are for looking only: buying still happens at each vendor.
--
-- Layout (the shops face +Z, toward the spawn):
--   upper floor  y = 18, x -64..64, z -16..8   Pet Gym, Garden Decor, Garden Defense
--   ramps        x 52..64 on both sides, from z = 42 on the ground up to z = 8
--   ground       Seed Shop, Rancher Roy, Boutique, Market under the balcony

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Abilities = require(Shared.Abilities)
local Bugs = require(Shared.Bugs)
local Cosmetics = require(Shared.Cosmetics)
local Decor = require(Shared.Decor)
local Gnomes = require(Shared.Gnomes)
local Mutations = require(Shared.Mutations)
local Pets = require(Shared.Pets)
local Products = require(Shared.Products)
local Seeds = require(Shared.Seeds)
local Snacks = require(Shared.Snacks)

local Mall = {}

Mall.FloorY = 18 -- top of the upper floor
Mall.Gym = Vector3.new(-36, 18, -8)
Mall.Decor = Vector3.new(0, 18, -9)
Mall.Defense = Vector3.new(36, 18, -7)
Mall.Boutique = Vector3.new(13, 0, 0) -- ground floor, where the Pet Gym used to be
Mall.FoodCart = Vector3.new(15, 0.2, 29) -- on the plaza, in front of the mall

local rgb = Color3.fromRGB
local CREAM = rgb(238, 232, 220)
local TRIM = rgb(60, 70, 95)
local GLASS = rgb(190, 225, 245)
local GOLD = rgb(255, 205, 70)

local folder
local displays = {} -- { item = Part, mesh = SpecialMesh, name = TextLabel, price = TextLabel, items = {}, index = n }

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = folder
	return p
end

local function coins(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	-- In words: a coin picture can fail to draw on phones and be mistaken for Robux.
	return (out:gsub("^,", "")) .. " Coins"
end

-- The real thing in the case --------------------------------------------------
-- Every case shows a small copy of the actual item, made by the same code
-- that makes it in the world (crops, decor, gnomes), or a proper little prop
-- where the item is not a world object (eggs, snacks, packs, blasters).
local CropModels = require(Shared.CropModels)
local Services = script.Parent -- sibling services are required late, when a case is filled

local function prop(model, shape, size, cf, color, material)
	local p = Instance.new("Part")
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	p.CFrame = typeof(cf) == "CFrame" and cf or CFrame.new(cf)
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.Parent = model
	return p
end
local STAND = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder upright

local MAKE = {}

function MAKE.crop(model, entry)
	local plant = CropModels.build(entry.id)
	for _, child in plant:GetChildren() do
		child.Parent = model
	end
	if entry.tint then -- a mutated crop: its fruit glows in the mutation's colour
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Material ~= Enum.Material.LeafyGrass and p.Material ~= Enum.Material.Grass and p.Material ~= Enum.Material.Wood then
				p.Color = entry.tint
				p.Material = Enum.Material.Neon
			end
		end
	end
end

function MAKE.decor(model, entry)
	local built = require(Services.DecorService).buildModel(entry.id)
	for _, child in built:GetChildren() do
		child.Parent = model
	end
end

function MAKE.gnome(model, entry)
	local built = require(Services.GnomeService).buildModel(entry.gnome)
	for _, child in built:GetChildren() do
		child.Parent = model
	end
end

function MAKE.egg(model, entry)
	local shell = prop(model, "Ball", Vector3.new(2, 2, 2), Vector3.new(0, 1.3, 0), entry.color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1, 1.3, 1)
	mesh.Parent = shell
	local spot = Color3.new(1, 1, 1):Lerp(entry.color, 0.35)
	for i, at in { Vector3.new(0.75, 1.6, 0.55), Vector3.new(-0.7, 1.1, 0.65), Vector3.new(0.1, 0.8, -0.92), Vector3.new(-0.55, 1.9, -0.6), Vector3.new(0.85, 1, -0.4) } do
		local d = 0.45 + (i % 2) * 0.15
		prop(model, "Ball", Vector3.new(d, d, d), at, spot)
	end
	prop(model, "Cyl", Vector3.new(0.3, 1.6, 1.6), CFrame.new(0, 0.15, 0) * STAND, rgb(214, 180, 80), Enum.Material.Fabric) -- straw nest
end

function MAKE.gift(model, entry)
	prop(model, "Block", Vector3.new(2, 2, 2), Vector3.new(0, 1, 0), entry.color)
	prop(model, "Block", Vector3.new(2.06, 2.06, 0.4), Vector3.new(0, 1, 0), GOLD)
	prop(model, "Block", Vector3.new(0.4, 2.06, 2.06), Vector3.new(0, 1, 0), GOLD)
	for _, side in { -1, 1 } do
		prop(model, "Ball", Vector3.new(0.8, 0.5, 0.4), CFrame.new(side * 0.4, 2.25, 0) * CFrame.Angles(0, 0, side * math.rad(25)), GOLD)
	end
end

-- A mini garden wearing the skin: its lawn, a soil tile with a sprout, two posts.
function MAKE.skin(model, entry)
	local skin = Cosmetics.Skins[entry.skin]
	prop(model, "Block", Vector3.new(3, 0.4, 3), Vector3.new(0, 0.2, 0), skin.lawn, skin.material)
	prop(model, "Block", Vector3.new(1.3, 0.2, 1.3), Vector3.new(0, 0.5, 0), rgb(90, 60, 40))
	prop(model, "Block", Vector3.new(0.15, 0.6, 0.15), Vector3.new(0, 0.9, 0), rgb(70, 160, 60))
	prop(model, "Ball", Vector3.new(0.45, 0.45, 0.45), Vector3.new(0, 1.3, 0), skin.spark or rgb(120, 200, 80))
	for _, x in { -1.3, 1.3 } do
		prop(model, "Block", Vector3.new(0.25, 1.3, 0.25), Vector3.new(x, 1.05, -1.3), skin.post or rgb(150, 105, 65))
		prop(model, "Ball", Vector3.new(0.5, 0.5, 0.5), Vector3.new(x, 1.9, -1.3), skin.glow or GOLD, Enum.Material.Neon)
	end
end

local SNACK = {}
SNACK["Ice Cream"] = function(model)
	for i = 0, 3 do -- cone
		local w = 1.1 - i * 0.25
		prop(model, "Cyl", Vector3.new(0.45, w, w), CFrame.new(0, 1.5 - i * 0.42, 0) * STAND, rgb(225, 170, 100))
	end
	prop(model, "Ball", Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 2.2, 0), rgb(255, 210, 225))
	prop(model, "Ball", Vector3.new(1.1, 1.1, 1.1), Vector3.new(0, 3.1, 0), rgb(255, 245, 230))
	prop(model, "Ball", Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, 3.75, 0), rgb(220, 30, 50))
end
SNACK["Sour Lemon"] = function(model)
	local lemon = prop(model, "Ball", Vector3.new(1.8, 1.8, 1.8), Vector3.new(0, 1.1, 0), rgb(255, 235, 70))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1.3, 1, 1)
	mesh.Parent = lemon
	for _, x in { -1.2, 1.2 } do
		prop(model, "Ball", Vector3.new(0.4, 0.4, 0.4), Vector3.new(x, 1.1, 0), rgb(255, 235, 70))
	end
	prop(model, "Block", Vector3.new(0.7, 0.1, 0.4), CFrame.new(0.5, 2.05, 0) * CFrame.Angles(0, 0, math.rad(20)), rgb(70, 160, 60))
end
SNACK["Hot Pepper"] = function(model)
	for i = 0, 4 do -- a curved red pepper narrowing to a point
		local w = 0.95 - i * 0.17
		prop(model, "Ball", Vector3.new(w, w, w), Vector3.new(-0.9 + i * 0.5, 1.6 - i * i * 0.07, 0), rgb(230, 50, 40))
	end
	prop(model, "Block", Vector3.new(0.2, 0.6, 0.2), CFrame.new(-1.2, 2.1, 0) * CFrame.Angles(0, 0, math.rad(25)), rgb(70, 160, 60))
end
SNACK["Bubble Gum"] = function(model)
	prop(model, "Block", Vector3.new(1.6, 0.5, 0.9), Vector3.new(0, 0.3, 0), rgb(255, 130, 200))
	local bubble = prop(model, "Ball", Vector3.new(2.2, 2.2, 2.2), Vector3.new(0, 1.9, 0), rgb(255, 150, 210), Enum.Material.Glass)
	bubble.Transparency = 0.35
end
SNACK["Rainbow Cookie"] = function(model)
	prop(model, "Cyl", Vector3.new(0.5, 2.4, 2.4), CFrame.new(0, 1.3, 0) * CFrame.Angles(0, math.pi / 2, 0), rgb(215, 165, 100))
	local dots = { rgb(255, 70, 90), rgb(255, 200, 40), rgb(70, 210, 110), rgb(70, 150, 255), rgb(200, 90, 255), rgb(255, 130, 200) }
	for i, c in dots do
		local a = i / #dots * math.pi * 2
		for _, z in { -0.28, 0.28 } do
			prop(model, "Ball", Vector3.new(0.35, 0.35, 0.35), Vector3.new(math.cos(a) * 0.75, 1.3 + math.sin(a) * 0.75, z), c)
		end
	end
end
function MAKE.snack(model, entry)
	SNACK[entry.id](model)
end

-- The same parts as the blaster in a player's hand (see BlasterService).
function MAKE.blaster(model, entry)
	local grow = 1 + (entry.tier - 1) * 0.18
	local base = CFrame.new(0, 1.2, 0)
	prop(model, "Block", Vector3.new(0.5, 0.7, 1.6) * grow, base, entry.color)
	prop(model, "Block", Vector3.new(0.3, 0.3, 1.0) * grow, base * CFrame.new(0, 0.1 * grow, -1.2 * grow), rgb(245, 245, 245))
	prop(model, "Ball", Vector3.new(0.75, 0.75, 0.75) * grow, base * CFrame.new(0, 0.6 * grow, 0.3 * grow), rgb(120, 210, 255), Enum.Material.Glass)
	prop(model, "Block", Vector3.new(0.3, 0.6, 0.35) * grow, base * CFrame.new(0, -0.55 * grow, 0.4 * grow), rgb(255, 220, 60))
end

function MAKE.confetti(model)
	local party = { rgb(255, 70, 90), rgb(255, 200, 40), rgb(70, 210, 110), rgb(70, 150, 255), rgb(200, 90, 255) }
	local base = CFrame.new(0, 1.3, 0)
	local along = CFrame.Angles(0, math.pi / 2, 0)
	prop(model, "Cyl", Vector3.new(1.3, 1.0, 1.0), base * along, party[1])
	prop(model, "Cyl", Vector3.new(0.35, 1.15, 1.15), base * CFrame.new(0, 0, -0.75) * along, party[2])
	prop(model, "Cyl", Vector3.new(0.35, 1.35, 1.35), base * CFrame.new(0, 0, -1.1) * along, party[4])
	prop(model, "Cyl", Vector3.new(0.3, 1.6, 1.6), base * CFrame.new(0, 0, -1.42) * along, party[3])
	prop(model, "Ball", Vector3.new(0.6, 0.6, 0.6), base * CFrame.new(0, 0, 0.85), party[5])
	prop(model, "Block", Vector3.new(0.3, 0.6, 0.35), base * CFrame.new(0, -0.7, 0.2), party[2])
end

-- A short run of the garden fence in that material.
function MAKE.fence(model, entry)
	for _, x in { -1.4, 0, 1.4 } do
		prop(model, "Block", Vector3.new(0.4, 2.2, 0.4), Vector3.new(x, 1.1, 0), entry.color, entry.material)
	end
	for _, y in { 0.8, 1.7 } do
		prop(model, "Block", Vector3.new(3.2, 0.3, 0.2), Vector3.new(0, y, 0), entry.color, entry.material)
	end
end

-- Builds the entry's model, shrunk to fit the case and standing on the
-- pedestal at `position`. Returns nil if it cannot be built.
local function showcase(entry, position)
	local make = entry.kind and MAKE[entry.kind]
	if not make then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "DisplayModel"
	local ok, err = pcall(make, model, entry)
	if not ok then
		warn("[Mall] could not build", entry.name, err)
		model:Destroy()
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("WeldConstraint") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("PointLight") then
			d:Destroy()
		end
	end
	model.WorldPivot = CFrame.new(0, 0, 0)
	local size = model:GetExtentsSize()
	model:ScaleTo(math.min(3.4 / math.max(size.X, size.Z, 0.1), 3.6 / math.max(size.Y, 0.1), 2.5))
	model:PivotTo(CFrame.new(position))
	model.Parent = folder
	CollectionService:AddTag(model, "WindowSpin")
	return model
end

-- Each case is a deal: one item for DEAL_SECONDS, at DEAL_OFF off its Coin
-- price for the first DEAL_LIMIT a player buys (each player has their own
-- two, so nobody can use up someone else's). Only things bought on the spot
-- for Coins are discounted; Robux prices are never discounted or limited.
local DEAL_SECONDS = 15 * 60
local DEAL_OFF = 0.15
local DEAL_LIMIT = 2
local changeAt = 0

local function dealPrice(entry)
	return entry.cost and entry.cost >= 20 and (entry.cost - math.floor(entry.cost * DEAL_OFF)) or nil
end

local function show(display)
	local entry = display.items[display.index]
	if display.model then
		display.model:Destroy()
		display.model = nil
	end
	display.model = showcase(entry, display.stand)
	display.item.Transparency = display.model and 1 or 0 -- the plain shape only if the model failed
	display.item.Color = entry.color
	display.item.Material = entry.neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	if entry.shape == "box" then
		display.mesh.MeshType = Enum.MeshType.Brick
		display.mesh.Scale = Vector3.new(0.9, 0.9, 0.9)
	elseif entry.shape == "egg" then
		display.mesh.MeshType = Enum.MeshType.Sphere
		display.mesh.Scale = Vector3.new(0.8, 1.25, 0.8)
	elseif entry.shape == "packet" then
		display.mesh.MeshType = Enum.MeshType.Brick
		display.mesh.Scale = Vector3.new(0.75, 1, 0.12)
	else
		display.mesh.MeshType = Enum.MeshType.Sphere
		display.mesh.Scale = Vector3.new(1, 1, 1)
	end
	display.name.Text = entry.name
	local deal = dealPrice(entry)
	local was = entry.cost and coins(entry.cost):gsub(" Coins", "") or ""
	display.price.Text = deal and ("<s>%s</s>  now %s"):format(was, coins(deal)) or entry.price
	if display.prompt then
		display.prompt.ActionText = entry.action or "Buy"
		display.prompt.ObjectText = deal and ("%s: %s (deal, %d each)"):format(entry.name, coins(deal), DEAL_LIMIT) or ("%s: %s"):format(entry.name, entry.price)
	end
end

-- A glass case with one item turning inside it. `position` is on the floor.
-- `columnTo` (optional) continues the case up as a pillar to that height.
local function window(position, items, columnTo, header, shop, action)
	if #items == 0 then
		return
	end
	part({ Name = "DisplayBase", Size = Vector3.new(5, 1.5, 5), Position = position + Vector3.new(0, 0.75, 0), Color = TRIM, Material = Enum.Material.Metal })
	part({ Name = "Pedestal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 2.2, 2.2), CFrame = CFrame.new(position + Vector3.new(0, 1.9, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = rgb(250, 250, 250), CanCollide = false })
	local glass = part({ Name = "DisplayGlass", Size = Vector3.new(4.6, 5.5, 4.6), Position = position + Vector3.new(0, 4.25, 0), Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.75, CastShadow = false })
	part({ Name = "DisplayTop", Size = Vector3.new(5, 0.5, 5), Position = position + Vector3.new(0, 7.25, 0), Color = TRIM, Material = Enum.Material.Metal })
	if columnTo and columnTo > position.Y + 7.5 then
		local height = columnTo - (position.Y + 7.5)
		part({ Name = "Pillar", Size = Vector3.new(2.4, height, 2.4), Position = position + Vector3.new(0, 7.5 + height / 2, 0), Color = CREAM, Material = Enum.Material.Concrete })
	end
	local spot = Instance.new("PointLight")
	spot.Range = 7
	spot.Brightness = 0.45
	spot.Parent = glass

	local item = part({ Name = "DisplayItem", Size = Vector3.new(1.9, 1.9, 1.9), Position = position + Vector3.new(0, 3.9, 0), CanCollide = false, CanQuery = false, CastShadow = false })
	local mesh = Instance.new("SpecialMesh")
	mesh.Parent = item
	CollectionService:AddTag(item, "WindowSpin") -- the client turns it (see Mall.client.lua)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(7.5, 4.2) -- narrower than the gap between cases, so labels never run together
	gui.StudsOffset = Vector3.new(0, 5.6, 0)
	gui.MaxDistance = 28
	local function line(y, height, color)
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, height)
		t.Position = UDim2.fromScale(0, y)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.2
		t.Parent = gui
		return t
	end
	-- Top line: which shop this window belongs to. Then the item and its price.
	local display = { stand = position + Vector3.new(0, 3.05, 0), item = item, mesh = mesh, header = line(0, 0.22, rgb(170, 225, 255)), title = header or "", name = line(0.22, 0.36, Color3.new(1, 1, 1)), price = line(0.58, 0.26, GOLD), items = items, index = (#displays * 3) % #items + 1, used = {} }
	display.price.RichText = true
	display.header.Text = display.title
	-- "Next item in 12:30": counted down on each player's device (Mall.client.lua).
	local timer = line(0.84, 0.16, rgb(235, 235, 235))
	timer.Text = "Next item soon"
	CollectionService:AddTag(timer, "DealTimer")
	gui.Parent = glass
	-- Walk up and buy what the case is showing.
	if shop then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = action or "Open"
		prompt.ObjectText = header or ""
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = glass
		display.prompt = prompt
		display.at = position
		-- Buys the item on show right now (or opens its screen, see Main).
		prompt.Triggered:Connect(function(player)
			if Mall.onBuy then
				local entry = display.items[display.index]
				-- The deal, while this player still has some left at this case.
				local price = dealPrice(entry)
				local deal = nil
				if price and (display.used[player] or 0) < DEAL_LIMIT then
					deal = {
						off = entry.cost - price,
						used = function()
							display.used[player] = (display.used[player] or 0) + 1
							return DEAL_LIMIT - display.used[player]
						end,
					}
				end
				Mall.onBuy(player, shop, entry, deal)
			end
		end)
	end
	show(display)
	table.insert(displays, display)
end

local function sign(text, size, position, canvas)
	local board = part({ Name = "MallSign", Size = size, Position = position, Color = TRIM, Material = Enum.Material.Metal, CanCollide = false })
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = face
		surface.CanvasSize = canvas
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = GOLD
		label.Text = text
		label.Parent = surface
		surface.Parent = board
	end
end

-- What each window shows -----------------------------------------------------
local function seedItems()
	local list = {}
	for _, name in Seeds.Order do
		local info = Seeds.ByName[name]
		if info.wildOnly then
			continue
		end
		table.insert(list, { name = name .. " seeds", price = coins(info.cost), color = info.color, shape = "packet", id = name, cost = info.cost, kind = "crop" })
	end
	return list
end

local function eggItems()
	local list = {}
	for _, egg in Pets.Eggs do
		if egg.currency == "Coins" then
			table.insert(list, { name = egg.name, price = coins(egg.cost), color = egg.color, shape = "egg", id = egg.name, action = "Open", kind = "egg" })
		end
	end
	return list
end

local function marketItems()
	local list = {}
	for i, m in Mutations.List do
		local crop = Seeds.Order[(i - 1) % #Seeds.Order + 1]
		table.insert(list, { name = ("%s %s"):format(m.name, crop), price = ("sells for x%d"):format(m.multiplier), color = m.color, shape = "ball", neon = true, action = "Sell all crops", kind = "crop", id = crop, tint = m.color })
	end
	return list
end

local function packItems()
	local list = {}
	local colors = { rgb(255, 90, 120), rgb(90, 170, 255), rgb(255, 200, 60), rgb(150, 110, 255), rgb(90, 220, 140) }
	for i, pack in Products.Packs do
		local product = Products[pack.key]
		if product and product.id ~= 0 then
			table.insert(list, { name = product.name, price = ("%d Robux"):format(product.price), color = colors[i % #colors + 1], shape = "box", id = pack.key, pack = true, kind = "gift" })
		end
	end
	return list
end

local function skinItems()
	local list = {}
	for _, name in Cosmetics.SkinOrder do
		local skin = Cosmetics.Skins[name]
		local product = skin.product and Products[skin.product]
		local featuredNow = Cosmetics.featured(os.time()) == name
		if product and product.id ~= 0 and not skin.holiday and (not skin.featured or featuredNow) then
			table.insert(list, { name = product.name, price = ("%d Robux"):format(product.price), color = skin.lawn, shape = "box", id = skin.product, skin = name, kind = "skin" })
		end
	end
	return list
end

local function gymItems()
	local list = {}
	local colors = { speed = rgb(90, 200, 255), grow = rgb(110, 220, 110), luck = rgb(255, 215, 60), sell = rgb(255, 160, 60) }
	for _, ability in Abilities.List do
		table.insert(list, { name = ability.name, price = ability.text, color = colors[ability.kind] or rgb(220, 220, 220), shape = "ball", neon = ability.tier >= 3, action = "Open" })
	end
	return list
end

local function defenseItems()
	local list = {}
	for tier, blaster in Bugs.Blasters do
		table.insert(list, { name = blaster.name, price = blaster.cost > 0 and coins(blaster.cost) or "Free", color = blaster.color, shape = "box", action = "Open", kind = "blaster", tier = tier })
	end
	table.insert(list, { name = Bugs.Confetti.name, price = coins(Bugs.Confetti.cost), color = rgb(255, 70, 90), shape = "box", action = "Open", kind = "confetti" })
	for _, fence in Bugs.Fences do
		if fence.cost > 0 then
			table.insert(list, { name = fence.name .. " Fence", price = coins(fence.cost), color = fence.color, material = fence.material, shape = "box", action = "Open", kind = "fence" })
		end
	end
	for _, gnome in Gnomes.Enabled and Gnomes.List or {} do
		table.insert(list, { name = gnome.name, price = "in Gnome Crates", color = gnome.hat, shape = "egg", action = "Open", kind = "gnome", gnome = gnome })
	end
	return list
end

local function decorItems()
	local list = {}
	for _, item in Decor.List do
		if item.earn then
			continue -- earned, never sold
		end
		table.insert(list, { name = item.name, price = coins(item.cost), color = item.color, shape = "box", id = item.name, cost = item.cost, kind = "decor" })
	end
	return list
end

local function snackItems()
	local list = {}
	for _, snack in Snacks.List do
		table.insert(list, { name = snack.icon .. " " .. snack.name, price = coins(snack.cost), color = snack.color, shape = "ball", id = snack.name, cost = snack.cost, kind = "snack" })
	end
	return list
end

-- Building -------------------------------------------------------------------
function Mall.build()
	folder = Instance.new("Folder")
	folder.Name = "Mall"
	folder.Parent = workspace
	local top = Mall.FloorY

	-- Upper floor.
	part({ Name = "UpperFloor", Size = Vector3.new(128, 1.5, 24), Position = Vector3.new(0, top - 0.75, -4), Color = CREAM, Material = Enum.Material.Concrete })
	part({ Name = "FloorTrim", Size = Vector3.new(128, 1.7, 0.4), Position = Vector3.new(0, top - 0.75, 8.2), Color = TRIM, Material = Enum.Material.Metal, CanCollide = false })
	-- No back wall (Mac asked for it gone): a glass rail keeps players on the
	-- upper floor, and two posts hold up the mall sign.
	part({ Name = "BackRail", Size = Vector3.new(128, 3.5, 0.4), Position = Vector3.new(0, top + 1.75, -15.8), Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.6, CastShadow = false })
	for _, side in { -1, 1 } do
		part({ Name = "SignPost", Size = Vector3.new(1, 35 - top, 1), Position = Vector3.new(side * 20, top + (35 - top) / 2, -16), Color = TRIM, Material = Enum.Material.Metal })
	end
	-- Glass rails: along the balcony (open at the two ramps) and at both ends.
	part({ Name = "BalconyRail", Size = Vector3.new(104, 3.5, 0.4), Position = Vector3.new(0, top + 1.75, 7.8), Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.6, CastShadow = false })
	for _, side in { -1, 1 } do
		part({ Name = "EndRail", Size = Vector3.new(0.4, 3.5, 24), Position = Vector3.new(side * 63.8, top + 1.75, -4), Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.6, CastShadow = false })
		-- Corner pillars under the ends of the floor.
		part({ Name = "Pillar", Size = Vector3.new(2.4, top - 1.5, 2.4), Position = Vector3.new(side * 62.5, (top - 1.5) / 2, -14), Color = CREAM, Material = Enum.Material.Concrete })
	end
	-- Lights under the balcony so the ground-floor shops are not in the dark.
	for _, x in { -44, -15, 15, 44 } do
		local strip = part({ Name = "CeilingLight", Size = Vector3.new(10, 0.3, 1), Position = Vector3.new(x, top - 1.7, 5), Color = rgb(235, 225, 195), Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false })
		local light = Instance.new("PointLight")
		light.Range = 22
		light.Brightness = 0.45
		light.Color = rgb(255, 240, 210)
		light.Parent = strip
	end

	-- Ramps at the two front corners, styled like escalators.
	local rise, run = top, 34
	local length = math.sqrt(rise * rise + run * run)
	local angle = math.atan2(rise, run)
	for _, side in { -1, 1 } do
		local centre = Vector3.new(side * 58, rise / 2 - 0.5 * math.cos(angle), 8 + run / 2 - 0.5 * math.sin(angle))
		local slope = CFrame.new(centre) * CFrame.Angles(angle, 0, 0)
		part({ Name = "Ramp", Size = Vector3.new(12, 1, length), CFrame = slope, Color = rgb(70, 75, 85), Material = Enum.Material.DiamondPlate })
		for _, edge in { -1, 1 } do
			part({ Name = "RampRail", Size = Vector3.new(0.4, 3.2, length), CFrame = slope * CFrame.new(edge * 5.8, 2.1, 0), Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.6, CastShadow = false })
			part({ Name = "RampStripe", Size = Vector3.new(0.5, 0.1, length), CFrame = slope * CFrame.new(edge * 5.2, 0.55, 0), Color = GOLD, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		end
		-- An arch over the foot of each ramp says what is upstairs.
		for _, edge in { -1, 1 } do
			part({ Name = "ArchPost", Size = Vector3.new(0.8, 11, 0.8), Position = Vector3.new(side * 58 + edge * 6.4, 5.5, 43), Color = TRIM, Material = Enum.Material.Metal })
		end
		sign("⬆ UPSTAIRS: Pet Gym • Decor • Defense", Vector3.new(13.6, 2.6, 0.5), Vector3.new(side * 58, 12, 43), Vector2.new(680, 130))
	end

	sign("★ SWARM MALL ★", Vector3.new(44, 6, 0.6), Vector3.new(0, 38, -16), Vector2.new(880, 120))

	-- Window displays. Downstairs they stand between the shops and hold up
	-- the balcony; upstairs they stand between the three stores.
	local under = top - 1.5
	window(Vector3.new(-50, 0, 5), seedItems(), under, "🌱 Seed Shop", "seeds")
	window(Vector3.new(-25.5, 0, 5), eggItems(), under, "🥚 Rancher Roy's Eggs", "pets")
	window(Vector3.new(0, 0, 5), packItems(), under, "🎁 Boutique Packs", "boutique")
	window(Vector3.new(25.5, 0, 5), marketItems(), under, "💰 Market", "market", "Sell all crops")
	window(Vector3.new(50, 0, 5), skinItems(), under, "🎨 Boutique Garden Skins", "boutique")
	-- (No case for the Pet Gym: an Ability is not a thing you can put on show.)
	window(Vector3.new(-12, top, -4), decorItems(), nil, "🪑 Garden Decor", "decor")
	window(Vector3.new(19, top, -4), defenseItems(), nil, "🛡️ Garden Defense", "defense")
	window(Mall.FoodCart + Vector3.new(-7.5, -0.2, 0), snackItems(), nil, "🍦 Chef Crumb's Snacks", "snacks")

	-- Every 15 minutes each case moves to its next item and everyone's deal
	-- count starts again.
	changeAt = os.time() + DEAL_SECONDS
	workspace:SetAttribute("DealChangeAt", workspace:GetServerTimeNow() + DEAL_SECONDS)
	for _, display in displays do
		pcall(show, display)
	end
	task.spawn(function()
		while true do
			task.wait(30)
			local change = os.time() >= changeAt
			if change then
				changeAt = os.time() + DEAL_SECONDS
				workspace:SetAttribute("DealChangeAt", workspace:GetServerTimeNow() + DEAL_SECONDS)
			end
			for _, display in displays do
				if change then
					display.index = display.index % #display.items + 1
					display.used = {}
					local ok, err = pcall(show, display)
					if not ok then
						warn("[Mall] display failed:", err)
					end
				end
			end
		end
	end)
end

-- Used by the boot test: builds every item of every case once and counts
-- how many came out as real models.
function Mall.selfTest()
	local built, total = 0, 0
	for _, display in displays do
		for _, entry in display.items do
			total += 1
			local model = showcase(entry, display.stand)
			if model then
				built += 1
				model:Destroy()
			end
		end
	end
	return built, total
end

function Mall.removePlayer(player)
	for _, display in displays do
		display.used[player] = nil
	end
end

return Mall
