-- Builds a little plant model for every crop out of plain parts (no assets).
--
-- CropModels.build(seedName) returns an unparented Model named "Plant" at full
-- ripe size, standing on y = 0 and centred on the origin. The model's pivot is
-- at its base (WorldPivot = origin, PrimaryPart deliberately left unset), so:
--     model:PivotTo(CFrame.new(tileTopCentre))  -- puts it on the soil
--     model:ScaleTo(s)                          -- grows it upward from the soil

local Seeds = require(script.Parent.Seeds)

local CropModels = {}

local HALF_PI = math.pi / 2
local TAU = math.pi * 2

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local LEAFY = Enum.Material.LeafyGrass
local GRASS = Enum.Material.Grass
local WOOD = Enum.Material.Wood

local LEAF = Color3.fromRGB(70, 160, 60)
local LEAF_DARK = Color3.fromRGB(45, 120, 50)
local LEAF_LIGHT = Color3.fromRGB(120, 200, 80)
local STEM = Color3.fromRGB(80, 150, 60)
local WOOD_COLOR = Color3.fromRGB(150, 105, 65)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.new(0, 0, 0)

----------------------------------------------------------------------
-- Part helpers
----------------------------------------------------------------------

local function make(model: Model, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SMOOTH
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	-- Only chunky pieces cast shadows.
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 2
	p.Parent = model
	return p
end

local function block(model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return make(model, Enum.PartType.Block, size, cf, color, material)
end

local function ball(model, diameter: number, pos: Vector3, color: Color3, material: Enum.Material?): Part
	return make(model, Enum.PartType.Ball, Vector3.new(diameter, diameter, diameter), CFrame.new(pos), color, material)
end

-- A cylinder whose axis runs along cf's Y axis (so CFrame.new(pos) stands upright).
-- Short and wide = a disc.
local function cyl(model, diameter: number, height: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return make(
		model,
		Enum.PartType.Cylinder,
		Vector3.new(height, diameter, diameter),
		cf * CFrame.Angles(0, 0, HALF_PI),
		color,
		material
	)
end

-- A flat leaf blade growing outward from the plant's centre line.
-- yaw: direction around the plant; y: height it attaches at; r0: distance from
-- the centre line where it starts; tilt: radians it angles upward (negative droops).
local function leaf(model, yaw: number, y: number, r0: number, length: number, width: number, tilt: number, color: Color3, material: Enum.Material?): Part
	local cf = CFrame.Angles(0, yaw, 0)
		* CFrame.new(r0, y, 0)
		* CFrame.Angles(0, 0, tilt)
		* CFrame.new(length / 2, 0, 0)
	return block(model, Vector3.new(length, 0.15, width), cf, color, material or LEAFY)
end

local function glow(parent: Instance, color: Color3, brightness: number, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
end

local function darker(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

local function lighter(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

----------------------------------------------------------------------
-- Crop builders: each gets (model, seedColor)
----------------------------------------------------------------------

local builders: { [string]: (Model, Color3) -> () } = {}

-- Common ------------------------------------------------------------

builders["Carrot"] = function(m, color)
	-- Tapered orange root poking out of the soil (thin at the bottom).
	cyl(m, 0.7, 0.5, CFrame.new(0, 0.25, 0), darker(color, 0.12))
	cyl(m, 1.05, 0.6, CFrame.new(0, 0.8, 0), color)
	cyl(m, 1.4, 0.7, CFrame.new(0, 1.45, 0), color)
	cyl(m, 0.7, 0.15, CFrame.new(0, 1.85, 0), LEAF_DARK)
	-- Feathery tops: a tall centre frond and a fan of five around it.
	local crown = CFrame.new(0, 1.8, 0)
	block(m, Vector3.new(0.25, 2.8, 0.6), crown * CFrame.new(0, 1.4, 0), LEAF, LEAFY)
	for i = 0, 4 do
		local base = crown * CFrame.Angles(0, i * TAU / 5, 0) * CFrame.Angles(0, 0, -0.5)
		block(m, Vector3.new(0.25, 2.3, 0.6), base * CFrame.new(0, 1.15, 0), i % 2 == 0 and LEAF or LEAF_LIGHT, LEAFY)
		if i % 2 == 0 then
			ball(m, 0.75, (base * CFrame.new(0, 2.3, 0)).Position, LEAF_LIGHT, LEAFY)
		end
	end
end

builders["Lettuce"] = function(m, color)
	-- Pale heart wrapped in two rings of round leaves.
	ball(m, 2.2, Vector3.new(0, 1.3, 0), lighter(color, 0.35), LEAFY)
	for i = 0, 4 do
		local cf = CFrame.Angles(0, i * TAU / 5, 0) * CFrame.new(0.95, 1.4, 0) * CFrame.Angles(0, 0, -1.1)
		cyl(m, 2.4, 0.3, cf, color, LEAFY)
	end
	for i = 0, 5 do
		local cf = CFrame.Angles(0, (i + 0.5) * TAU / 6, 0) * CFrame.new(1.5, 0.95, 0) * CFrame.Angles(0, 0, -0.6)
		cyl(m, 2.8, 0.3, cf, darker(color, 0.25), LEAFY)
	end
end

-- Uncommon ----------------------------------------------------------

builders["Corn"] = function(m, color)
	cyl(m, 0.5, 6, CFrame.new(0, 3, 0), STEM, GRASS)
	-- Tassel on top.
	cyl(m, 0.3, 1, CFrame.new(0, 6.45, 0), Color3.fromRGB(225, 195, 120))
	-- Long arching leaves up the stalk.
	local heights = { 1.1, 2.1, 3.1, 4.3, 5.2 }
	for i, y in heights do
		leaf(m, i * 2.4, y, 0.15, 2.5, 0.7, 0.55, i % 2 == 0 and LEAF or LEAF_DARK)
	end
	-- Two cobs: green husk at the bottom, yellow kernels above.
	for i, y in { 2.4, 3.7 } do
		local base = CFrame.Angles(0, 0.6 + i * math.pi, 0) * CFrame.new(0.4, y, 0) * CFrame.Angles(0, 0, -0.4)
		cyl(m, 0.95, 0.9, base * CFrame.new(0, 0.45, 0), LEAF_LIGHT, GRASS)
		cyl(m, 0.8, 1.6, base * CFrame.new(0, 0.9, 0), color)
		ball(m, 0.8, (base * CFrame.new(0, 1.7, 0)).Position, color)
	end
end

builders["Tomato"] = function(m, color)
	-- Wooden stake with a vine climbing it.
	block(m, Vector3.new(0.3, 5.6, 0.3), CFrame.new(0, 2.8, 0), WOOD_COLOR, WOOD)
	cyl(m, 0.3, 5, CFrame.new(0.3, 2.5, 0), STEM, GRASS)
	ball(m, 1.3, Vector3.new(0.2, 5.2, 0), LEAF, LEAFY)
	local leafHeights = { 1.0, 2.0, 2.9, 3.8, 4.6 }
	for i, y in leafHeights do
		leaf(m, i * 2.2 + 0.4, y, 0.2, 1.6, 0.9, 0.3, i % 2 == 0 and LEAF or LEAF_DARK)
	end
	-- Red tomatoes hanging at different heights; the big ones get a green cap.
	local fruits = {
		{ 1.0, 1.3, 0.3, 1.2 },
		{ -0.9, 2.2, 0.5, 1.2 },
		{ 0.3, 3.0, -1.0, 1.1 },
		{ 0.9, 3.9, 0.6, 1.0 },
		{ -0.8, 4.3, -0.5, 0.9 },
	}
	for i, f in fruits do
		ball(m, f[4], Vector3.new(f[1], f[2], f[3]), color)
		if i <= 3 then
			cyl(m, 0.5, 0.15, CFrame.new(f[1], f[2] + f[4] / 2, f[3]), LEAF_DARK)
		end
	end
end

-- Rare --------------------------------------------------------------

builders["Pumpkin"] = function(m, color)
	-- Ribbed body: a core ball with six overlapping lobes around it.
	ball(m, 2.9, Vector3.new(0, 1.5, 0), darker(color, 0.15))
	for i = 0, 5 do
		local pos = (CFrame.Angles(0, i * TAU / 6, 0) * CFrame.new(0.65, 1.45, 0)).Position
		ball(m, 2.5, pos, color)
	end
	-- Stubby bent stem.
	cyl(m, 0.5, 0.9, CFrame.new(0, 3.05, 0) * CFrame.Angles(0, 0, -0.25), Color3.fromRGB(95, 125, 55), WOOD)
	-- Vine trailing along the soil with two big leaves and a curl.
	cyl(m, 0.25, 1.8, CFrame.new(1.9, 0.15, 0.5) * CFrame.Angles(0, 0.3, HALF_PI), STEM, GRASS)
	cyl(m, 1.4, 0.15, CFrame.new(2.15, 0.5, 1.2) * CFrame.Angles(0.25, 0, 0), LEAF, LEAFY)
	cyl(m, 1.2, 0.15, CFrame.new(2.2, 0.45, -0.4) * CFrame.Angles(-0.25, 0, 0.2), LEAF_DARK, LEAFY)
	ball(m, 0.4, Vector3.new(2.7, 0.25, 0.3), LEAF_LIGHT, GRASS)
end

-- An egg-shaped piece: a block wearing a sphere mesh, so it can be longer
-- one way than the others (a Ball part is always perfectly round).
local function oval(model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = block(model, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

builders["Watermelon"] = function(m, color)
	-- A fat oval melon lying on its side, light green with dark stripes
	-- running from end to end, and a cut slice showing the red inside.
	local centre = CFrame.new(-0.2, 1.4, 0.2)
	local rind = lighter(color, 0.25)
	local stripe = darker(color, 0.45)
	oval(m, Vector3.new(4.3, 2.8, 2.8), centre, rind)
	-- Each stripe is a thin oval slice through the melon's long middle, a
	-- hair bigger than the melon, so only its edge shows: one band down each side.
	for i = 0, 5 do
		oval(m, Vector3.new(4.36, 2.86, 0.42), centre * CFrame.Angles(i * math.pi / 6, 0, 0), stripe)
	end
	ball(m, 0.3, (centre * CFrame.new(-2.12, 0, 0)).Position, STEM, GRASS) -- where the stalk joins
	-- The slice, leaning in front: red flesh, white line, green rind, black seeds.
	local slice = CFrame.new(1.9, 0, 2.1) * CFrame.Angles(0, math.rad(-25), 0)
	local red = Color3.fromRGB(235, 55, 70)
	local flesh = Instance.new("WedgePart")
	flesh.Size = Vector3.new(0.45, 1.5, 1.1)
	flesh.Color = red
	flesh.Material = SMOOTH
	flesh.Anchored = true
	flesh.CanCollide = false
	flesh.CanQuery = false
	flesh.CanTouch = false
	flesh.CastShadow = false
	-- A wedge is tallest on its +Z side: two of them, tall sides together, make the point.
	flesh.CFrame = slice * CFrame.new(0, 1.05, -0.55)
	flesh.Parent = m
	local other = flesh:Clone()
	other.CFrame = slice * CFrame.new(0, 1.05, 0.55) * CFrame.Angles(0, math.pi, 0)
	other.Parent = m
	block(m, Vector3.new(0.47, 0.12, 2.2), slice * CFrame.new(0, 0.24, 0), Color3.fromRGB(245, 245, 225))
	block(m, Vector3.new(0.5, 0.18, 2.3), slice * CFrame.new(0, 0.09, 0), stripe)
	for _, seed in { Vector3.new(0, 0.6, -0.45), Vector3.new(0, 0.6, 0.45), Vector3.new(0, 0.95, 0), Vector3.new(0, 0.55, 0) } do
		block(m, Vector3.new(0.5, 0.16, 0.1), slice * CFrame.new(seed) * CFrame.Angles(0.5, 0, 0), Color3.fromRGB(25, 20, 20))
	end
	-- Vine behind it with a stalk to the melon and three leaves.
	cyl(m, 0.25, 4.4, CFrame.new(0, 0.15, -1.6) * CFrame.Angles(0, 0, HALF_PI), STEM, GRASS)
	cyl(m, 0.22, 1.5, CFrame.new(-2.3, 0.85, -0.8) * CFrame.Angles(-0.9, 0, 0), STEM, GRASS)
	cyl(m, 1.3, 0.15, CFrame.new(-1.3, 0.5, -2.0) * CFrame.Angles(0.3, 0, 0), LEAF, LEAFY)
	cyl(m, 1.4, 0.15, CFrame.new(0.3, 0.55, -2.1) * CFrame.Angles(0.35, 0, 0.1), LEAF_DARK, LEAFY)
	cyl(m, 1.2, 0.15, CFrame.new(1.8, 0.5, -2.0) * CFrame.Angles(0.3, 0, -0.1), LEAF, LEAFY)
end

-- Epic --------------------------------------------------------------

builders["Glow Mushroom"] = function(m, color)
	local stemColor = Color3.fromRGB(230, 245, 240)
	-- { x, z, stem height, stem diameter, cap diameter }
	local shrooms = {
		{ 0.2, 0.4, 2.6, 0.8, 3.0 },
		{ -1.6, -0.8, 1.6, 0.55, 1.9 },
		{ 1.6, -1.1, 1.0, 0.45, 1.4 },
	}
	for i, s in shrooms do
		local x, z, h, d, cap = s[1], s[2], s[3], s[4], s[5]
		cyl(m, d, h, CFrame.new(x, h / 2, z), stemColor)
		-- Cap: a wide brim with a glowing dome on top.
		cyl(m, cap, cap * 0.14, CFrame.new(x, h + cap * 0.07, z), darker(color, 0.3))
		local dome = ball(m, cap * 0.78, Vector3.new(x, h + cap * 0.12, z), color, NEON)
		if i == 1 then
			glow(dome, color, 1.2, 12)
			-- Pale spots on the big cap.
			local top = Vector3.new(x, h + cap * 0.12, z)
			local r = cap * 0.39
			for _, dir in { Vector3.new(0.5, 0.8, 0.4), Vector3.new(-0.6, 0.7, 0.2), Vector3.new(0, 0.75, -0.65) } do
				ball(m, 0.45, top + dir.Unit * r, WHITE, NEON)
			end
		end
	end
end

builders["Dragon Pepper"] = function(m, color)
	-- Bushy little pepper plant.
	cyl(m, 0.4, 3.4, CFrame.new(0, 1.7, 0), STEM, GRASS)
	ball(m, 1.7, Vector3.new(0, 3.8, 0), LEAF, LEAFY)
	for i = 0, 4 do
		leaf(m, i * TAU / 5 + 0.3, 2.9 + (i % 2) * 0.5, 0.1, 1.8, 1.0, 0.15, i % 2 == 0 and LEAF_DARK or LEAF)
	end
	-- Three curved red peppers hanging down, each ending in a fiery tip.
	local ember = Color3.fromRGB(255, 150, 40)
	for i = 0, 2 do
		local hang = CFrame.Angles(0, i * TAU / 3 + 1.3, 0) * CFrame.new(1.15, 2.75, 0)
		cyl(m, 0.65, 1.0, hang * CFrame.new(0, -0.5, 0), color)
		local lower = hang * CFrame.new(0, -1.0, 0) * CFrame.Angles(0, 0, 0.35)
		cyl(m, 0.45, 0.9, lower * CFrame.new(0, -0.4, 0), darker(color, 0.1))
		ball(m, 0.38, (lower * CFrame.new(0, -0.9, 0)).Position, ember, NEON)
	end
end

-- Legendary ---------------------------------------------------------

builders["Moonflower"] = function(m, color)
	cyl(m, 0.35, 4.5, CFrame.new(0, 2.25, 0), LEAF_DARK, GRASS)
	leaf(m, 0.4, 1.2, 0.1, 1.9, 1.0, 0.4, LEAF)
	leaf(m, 0.4 + math.pi, 2.3, 0.1, 1.7, 0.9, 0.4, LEAF_DARK)
	-- Flower head: green cup, six pale petals opening upward, glowing heart.
	local head = CFrame.new(0, 4.75, 0)
	cyl(m, 1.3, 0.3, head * CFrame.new(0, -0.2, 0), LEAF)
	for i = 0, 5 do
		local cf = head * CFrame.Angles(0, i * TAU / 6, 0) * CFrame.new(1.05, 0.2, 0) * CFrame.Angles(0, 0, 0.45)
		cyl(m, 1.8, 0.2, cf, i % 2 == 0 and color or lighter(color, 0.5))
	end
	local heart = ball(m, 1.1, Vector3.new(0, 5.0, 0), Color3.fromRGB(255, 250, 215), NEON)
	glow(heart, color, 1.5, 14)
	-- Little motes of moonlight drifting around the bloom.
	ball(m, 0.28, Vector3.new(1.6, 6.2, 0.6), color, NEON)
	ball(m, 0.22, Vector3.new(-1.4, 6.5, -0.5), WHITE, NEON)
	ball(m, 0.25, Vector3.new(-0.3, 6.7, 1.3), color, NEON)
end

builders["Candy Tree"] = function(m, color)
	-- Candy-cane trunk.
	cyl(m, 0.9, 3.2, CFrame.new(0, 1.6, 0), WHITE)
	local red = Color3.fromRGB(235, 50, 70)
	for _, y in { 0.6, 1.5, 2.4 } do
		cyl(m, 0.97, 0.35, CFrame.new(0, y, 0) * CFrame.Angles(0, 0, 0.3), red)
	end
	-- Cotton-candy canopy in the seed's pink.
	local top = Vector3.new(0, 4.5, 0)
	local topCanopy = ball(m, 3.2, top, color, Enum.Material.Fabric)
	ball(m, 2.3, Vector3.new(1.15, 3.7, 0.5), lighter(color, 0.2), Enum.Material.Fabric)
	ball(m, 2.3, Vector3.new(-1.1, 3.8, 0.6), lighter(color, 0.2), Enum.Material.Fabric)
	ball(m, 2.3, Vector3.new(0, 3.7, -1.2), darker(color, 0.08), Enum.Material.Fabric)
	glow(topCanopy, color, 0.8, 12)
	-- Sweets stuck all over it; a couple of them glow.
	local sweets = {
		{ Vector3.new(0, 1, 0), Color3.fromRGB(255, 235, 90), true },
		{ Vector3.new(1, 0.7, -0.6), Color3.fromRGB(110, 220, 255), false },
		{ Vector3.new(-1, 0.6, -0.5), Color3.fromRGB(150, 255, 140), false },
		{ Vector3.new(0.3, 0.6, 1), Color3.fromRGB(255, 255, 255), true },
		{ Vector3.new(-0.7, 0.9, 0.5), Color3.fromRGB(190, 120, 255), false },
		{ Vector3.new(0.8, 0.9, 0.3), red, false },
	}
	for _, s in sweets do
		ball(m, 0.6, top + (s[1] :: Vector3).Unit * 1.6, s[2] :: Color3, s[3] and NEON or SMOOTH)
	end
end

-- Mythic ------------------------------------------------------------

builders["Starfruit Vine"] = function(m, color)
	-- Wooden trellis.
	block(m, Vector3.new(0.3, 5.6, 0.3), CFrame.new(-1.9, 2.8, 0), WOOD_COLOR, WOOD)
	block(m, Vector3.new(0.3, 5.6, 0.3), CFrame.new(1.9, 2.8, 0), WOOD_COLOR, WOOD)
	block(m, Vector3.new(4.4, 0.3, 0.3), CFrame.new(0, 5.45, 0), WOOD_COLOR, WOOD)
	-- Vine climbing one post and running along the top.
	cyl(m, 0.3, 5.5, CFrame.new(-1.9, 2.75, 0.28), STEM, GRASS)
	cyl(m, 0.35, 4.6, CFrame.new(0, 5.75, 0) * CFrame.Angles(0, 0, HALF_PI), STEM, GRASS)
	for i, x in { -1.5, -0.5, 0.6, 1.6 } do
		local side = i % 2 == 0 and 1 or -1
		cyl(m, 1.2, 0.15, CFrame.new(x, 5.95, side * 0.55) * CFrame.Angles(side * 0.5, 0, 0), i % 2 == 0 and LEAF or LEAF_LIGHT, LEAFY)
	end
	-- Stars: two squares turned 45 degrees to each other; one of each pair glows.
	local function star(pos: Vector3, size: number, spin: number): Part
		local cf = CFrame.new(pos) * CFrame.Angles(0, spin, 0)
		block(m, Vector3.new(size, size, size * 0.4), cf, color)
		return block(m, Vector3.new(size, size, size * 0.4), cf * CFrame.Angles(0, 0, math.pi / 4), lighter(color, 0.3), NEON)
	end
	star(Vector3.new(-1.0, 4.3, 0), 0.9, 0.3)
	local middle = star(Vector3.new(0, 3.3, 0), 1.3, 0)
	star(Vector3.new(1.0, 4.3, 0), 0.9, -0.3)
	-- A crowning star above the trellis.
	star(Vector3.new(0, 6.5, 0), 0.7, 0)
	glow(middle, color, 2, 16)
end

-- Starbloom: grown from a star seed out of a meteor crater. A dark stem
-- with one big glowing star for a flower and two small ones budding.
builders["Starbloom"] = function(m, color)
	cyl(m, 0.3, 3.2, CFrame.new(0, 1.6, 0), STEM, GRASS)
	leaf(m, 0.4, 1.0, 0.1, 1.5, 0.8, 0.5, LEAF_DARK)
	leaf(m, 0.4 + math.pi, 1.5, 0.1, 1.4, 0.8, 0.5, LEAF)
	local function star(pos: Vector3, size: number): Part
		block(m, Vector3.new(size, size, size * 0.4), CFrame.new(pos), color)
		return block(m, Vector3.new(size, size, size * 0.4), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 4), lighter(color, 0.3), NEON)
	end
	local top = star(Vector3.new(0, 3.9, 0), 1.5)
	star(Vector3.new(-0.9, 2.5, 0), 0.6)
	star(Vector3.new(0.9, 2.9, 0), 0.6)
	glow(top, color, 1.5, 12)
end

-- Fallback ----------------------------------------------------------

local function buildSprout(m: Model, color: Color3)
	cyl(m, 0.35, 2.4, CFrame.new(0, 1.2, 0), STEM, GRASS)
	leaf(m, 0, 1.6, 0.1, 1.6, 0.9, 0.6, LEAF)
	leaf(m, math.pi, 1.9, 0.1, 1.6, 0.9, 0.6, LEAF_LIGHT)
	leaf(m, HALF_PI, 1.0, 0.1, 1.2, 0.7, 0.4, LEAF_DARK)
	ball(m, 0.7, Vector3.new(0, 2.6, 0), color)
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------

function CropModels.build(seedName: string): Model
	local model = Instance.new("Model")
	model.Name = "Plant"

	-- Invisible 1x1x1 anchor sitting on the soil plane.
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.CFrame = CFrame.new(0, 0.5, 0)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Massless = true
	root.Parent = model

	local info = Seeds.ByName[seedName]
	local color = if info then info.color else LEAF_LIGHT
	local builder = builders[seedName] or buildSprout
	builder(model, color)

	-- PrimaryPart is left unset on purpose: with no PrimaryPart the model
	-- pivots (and ScaleTo scales) around WorldPivot, which we pin to the base.
	model.WorldPivot = CFrame.new(0, 0, 0)

	return model
end

-- True if this seed has its own hand-built model (otherwise it gets the sprout).
function CropModels.has(seedName: string): boolean
	return builders[seedName] ~= nil
end

return CropModels
