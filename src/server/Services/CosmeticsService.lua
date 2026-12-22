-- Garden skins and pet outfits (see shared/Cosmetics.lua). Looks only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)

local CosmeticsService = {}

local DataService, onChanged, notify, PlotService, PetService
local decor = {} -- [Player] = Model of skin decorations

local function ensure(data)
	data.skins = data.skins or {}
	data.wear = data.wear or {} -- owned
	data.wearOn = data.wearOn or {} -- switched on
	data.meteorLooks = data.meteorLooks or {} -- owned
end

-- Only one hat shows at a time, so switching one on switches the others off.
local function oneHat(data, name)
	if Cosmetics.Wear[name].hat then
		for other, info in Cosmetics.Wear do
			if other ~= name and info.hat then
				data.wearOn[other] = nil
			end
		end
	end
end

-- Garden skins --------------------------------------------------------------
local function part(model, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = model
	return p
end

function CosmeticsService.applySkin(player)
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	ensure(data)
	local base = plot.model.Base
	-- Remember the plain look once, so taking a skin off puts it back.
	if not base:GetAttribute("PlainSaved") then
		base:SetAttribute("PlainSaved", true)
		base:SetAttribute("PlainColor", base.Color)
		base:SetAttribute("PlainMaterial", base.Material.Name)
	end
	if decor[player] then
		decor[player]:Destroy()
		decor[player] = nil
	end
	local skin = data.skin and data.skins[data.skin] and Cosmetics.Skins[data.skin]
	if not skin then
		base.Color = base:GetAttribute("PlainColor")
		base.Material = Enum.Material[base:GetAttribute("PlainMaterial")]
		return
	end
	base.Color = skin.lawn
	base.Material = skin.material
	local model = Instance.new("Model")
	model.Name = "Skin"
	local half = base.Size / 2
	-- A glowing ornament on each corner, and sparkles drifting over the lawn.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local foot = base.Position + Vector3.new(sx * (half.X + 1), 0, sz * (half.Z + 1))
			part(model, { Name = "Pole", Size = Vector3.new(0.7, 7, 0.7), Position = foot + Vector3.new(0, 3.5, 0), Color = skin.post, Material = Enum.Material.SmoothPlastic })
			local orb = part(model, { Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.6, 2.6), Position = foot + Vector3.new(0, 8, 0), Color = skin.glow, Material = Enum.Material.Neon })
			local light = Instance.new("PointLight")
			light.Color = skin.glow
			light.Range = 16
			light.Brightness = 1.5
			light.Parent = orb
		end
	end
	local emitter = part(model, { Name = "Sparkle", Size = Vector3.new(base.Size.X, 0.2, base.Size.Z), Position = base.Position + Vector3.new(0, 1.2, 0), Transparency = 1 })
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(skin.spark)
	sparks.LightEmission = 1
	sparks.Rate = 10
	sparks.Lifetime = NumberRange.new(2, 4)
	sparks.Speed = NumberRange.new(1, 2.5)
	sparks.Size = NumberSequence.new(0.45, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = emitter
	model.Parent = plot.model
	decor[player] = model
end

function CosmeticsService.ownsSkin(player, name)
	local data = DataService.get(player)
	return data ~= nil and data.skins ~= nil and data.skins[name] == true
end

function CosmeticsService.grantSkin(player, name)
	local data = DataService.get(player)
	if not data or not Cosmetics.Skins[name] then
		return
	end
	ensure(data)
	data.skins[name] = true
	data.skin = name
	CosmeticsService.applySkin(player)
	notify(player, ("%s Garden unlocked! Switch skins any time in the Shop."):format(name), Color3.fromRGB(255, 215, 0), true)
	onChanged(player)
end

-- Tapping a skin you own puts it on; tapping the one that is on takes it off.
function CosmeticsService.setSkin(player, name)
	local data = DataService.get(player)
	if not data or typeof(name) ~= "string" then
		return
	end
	ensure(data)
	if not data.skins[name] then
		return
	end
	data.skin = data.skin ~= name and name or nil
	CosmeticsService.applySkin(player)
	onChanged(player)
end

-- Pet outfits ---------------------------------------------------------------
local function bit(root, shape, size, offset, color, material)
	local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Name = "Outfit"
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = root.CFrame * (typeof(offset) == "CFrame" and offset or CFrame.new(offset))
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, p
	weld.Parent = p
	p.Parent = root
	return p
end

local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder upright
local GOLD = Color3.fromRGB(255, 205, 50)

-- A long cape: gathered at the neck, over the back, then hanging down behind
-- and getting wider towards the hem. The cloth is a wavy surface made of thin
-- triangles, which is what makes the folds. About 256 small parts, which is
-- fine because each player has one pet out.
local CAPE_WAVES = 4
local CAPE_STRIPS = 16 -- across; four per wave keeps the folds round
-- Each row of points: how far round the back (degrees), or where it hangs.
-- wide = half width, wave = depth of the folds; all in body radiuses.
local CAPE_ROWS = {
	{ angle = -8, wide = 0.45, wave = 0.025 },
	{ angle = 22, wide = 0.64, wave = 0.04 },
	{ angle = 52, wide = 0.78, wave = 0.055 },
	{ angle = 82, wide = 0.88, wave = 0.07 },
	{ y = -0.35, z = 1.24, wide = 0.98, wave = 0.09 },
}
local CAPE_LIGHT = Color3.fromRGB(240, 55, 45)
local CAPE_DARK = Color3.fromRGB(170, 20, 28)
local CAPE_TAIL_REACH = 1.7 -- body radiuses; shorter tails are tucked under the cape

-- One flat triangle of cloth, made of two wedges back to back.
local function cloth(root, a, b, c, thick, color)
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab > ac and ab > bc then
		a, c = c, a
	elseif ac > ab and ac > bc then
		a, b = b, a
	end
	-- b to c is now the longest side; the wedges meet under a.
	local toB, toC = b - a, c - a
	local back = (c - b).Unit
	local right = toC:Cross(toB).Unit
	local up = back:Cross(right).Unit
	local height = math.abs(toB:Dot(up))
	bit(root, "Wedge", Vector3.new(thick, height, math.abs(toB:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back), color).CastShadow = false
	bit(root, "Wedge", Vector3.new(thick, height, math.abs(toC:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back), color).CastShadow = false
end

-- A stubby tail would poke halfway through the cloth, so it is hidden. A long
-- one sticks out properly and stays.
local function tuckTail(root, r)
	local tail, reach = {}, 0
	for _, p in root:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Bit" then
			local at = (root.CFrame:Inverse() * p.CFrame).Position
			if math.abs(at.X) < 0.4 * r and at.Z > 0.85 * r then
				table.insert(tail, p)
				reach = math.max(reach, at.Z + math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2)
			end
		end
	end
	if reach < CAPE_TAIL_REACH * r then
		for _, p in tail do
			p.Transparency = 1
		end
	end
end

local function hangCape(root)
	local r = math.min(root.Size.X, root.Size.Y, root.Size.Z) / 2
	local function wave(u)
		return math.cos(u * CAPE_WAVES * math.pi) -- u runs -1 to 1 across the cape
	end
	local function at(row, u)
		local x = row.wide * u
		local lift = row.wave * (1 + wave(u))
		if row.angle then
			local a = math.rad(row.angle)
			local out = math.sqrt(1.1 ^ 2 - x * x) + lift
			return Vector3.new(x, math.cos(a) * out, math.sin(a) * out) * r
		end
		return Vector3.new(x, row.y, row.z - 0.3 * u * u + lift) * r
	end
	for i = 1, #CAPE_ROWS - 1 do
		local upper, lower = CAPE_ROWS[i], CAPE_ROWS[i + 1]
		for s = 1, CAPE_STRIPS do
			local u1, u2 = (s - 1) / CAPE_STRIPS * 2 - 1, s / CAPE_STRIPS * 2 - 1
			local a, b, c, d = at(upper, u1), at(upper, u2), at(lower, u1), at(lower, u2)
			local shade = CAPE_DARK:Lerp(CAPE_LIGHT, 0.5 + 0.5 * wave((u1 + u2) / 2))
			cloth(root, a, b, c, 0.05 * r, shade)
			cloth(root, b, c, d, 0.05 * r, shade)
		end
	end
	-- The gathered collar.
	local neck = { angle = CAPE_ROWS[1].angle, wide = CAPE_ROWS[1].wide, wave = 0.02 }
	for s = 1, 4 do -- short pieces, so it bends round the neck
		local from, to = at(neck, s / 2 - 1.5), at(neck, s / 2 - 1)
		bit(root, "Cyl", Vector3.new((to - from).Magnitude + 0.04 * r, r * 0.12, r * 0.12), CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0), CAPE_DARK)
	end
	tuckTail(root, r)
end

-- Puts the player's switched-on outfit pieces on one pet. `root` faces -Z.
function CosmeticsService.dress(player, root)
	local data = DataService.get(player)
	if not data then
		return
	end
	ensure(data)
	local centre = root:GetAttribute("HeadCentre") or Vector3.new(0, 0, 0)
	local r = root:GetAttribute("HeadRadius") or root.Size.Y / 2
	local top = centre + Vector3.new(0, r, 0)
	local on = data.wearOn
	if on.Crown then
		bit(root, "Cyl", Vector3.new(r * 0.5, r * 1.1, r * 1.1), CFrame.new(top + Vector3.new(0, r * 0.15, 0)) * UP, GOLD, Enum.Material.Neon)
		bit(root, "Ball", Vector3.new(r * 0.3, r * 0.3, r * 0.3), top + Vector3.new(0, r * 0.3, -r * 0.5), Color3.fromRGB(230, 40, 60), Enum.Material.Neon)
	elseif on["Party Hat"] then
		bit(root, "Cyl", Vector3.new(r * 0.5, r * 0.9, r * 0.9), CFrame.new(top + Vector3.new(0, r * 0.1, 0)) * UP, Color3.fromRGB(90, 160, 255))
		bit(root, "Cyl", Vector3.new(r * 0.5, r * 0.55, r * 0.55), CFrame.new(top + Vector3.new(0, r * 0.55, 0)) * UP, Color3.fromRGB(255, 90, 170))
		bit(root, "Ball", Vector3.new(r * 0.35, r * 0.35, r * 0.35), top + Vector3.new(0, r * 0.95, 0), Color3.fromRGB(255, 230, 80), Enum.Material.Neon)
	elseif on["Viking Helmet"] then
		bit(root, "Ball", Vector3.new(r * 1.5, r * 1.1, r * 1.5), top + Vector3.new(0, -r * 0.2, 0), Color3.fromRGB(150, 155, 165), Enum.Material.Metal)
		for _, side in { -1, 1 } do
			bit(root, "Block", Vector3.new(r * 0.2, r * 0.8, r * 0.2), CFrame.new(top + Vector3.new(side * r * 0.75, r * 0.3, 0)) * CFrame.Angles(0, 0, -side * math.rad(25)), Color3.fromRGB(245, 240, 220))
		end
	elseif on["Santa Hat"] or on["Elf Hat"] then
		local main = on["Santa Hat"] and Color3.fromRGB(215, 30, 40) or Color3.fromRGB(40, 160, 70)
		local trim = on["Santa Hat"] and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(215, 30, 40)
		bit(root, "Cyl", Vector3.new(r * 0.3, r * 1.25, r * 1.25), CFrame.new(top + Vector3.new(0, 0, 0)) * UP, trim)
		bit(root, "Cyl", Vector3.new(r * 0.45, r * 0.95, r * 0.95), CFrame.new(top + Vector3.new(0, r * 0.35, 0)) * UP, main)
		bit(root, "Cyl", Vector3.new(r * 0.45, r * 0.6, r * 0.6), CFrame.new(top + Vector3.new(0, r * 0.75, r * 0.1)) * UP, main)
		bit(root, "Ball", Vector3.new(r * 0.4, r * 0.4, r * 0.4), top + Vector3.new(0, r * 1.1, r * 0.25), on["Santa Hat"] and trim or Color3.fromRGB(255, 220, 60), on["Santa Hat"] and Enum.Material.SmoothPlastic or Enum.Material.Neon)
	elseif on["Top Hat"] then
		local black = Color3.fromRGB(25, 25, 30)
		bit(root, "Cyl", Vector3.new(r * 0.12, r * 1.5, r * 1.5), CFrame.new(top) * UP, black)
		bit(root, "Cyl", Vector3.new(r * 0.9, r * 0.95, r * 0.95), CFrame.new(top + Vector3.new(0, r * 0.5, 0)) * UP, black)
		bit(root, "Cyl", Vector3.new(r * 0.18, r * 1.0, r * 1.0), CFrame.new(top + Vector3.new(0, r * 0.18, 0)) * UP, Color3.fromRGB(200, 30, 50))
	elseif on["Wizard Hat"] then
		local purple = Color3.fromRGB(110, 60, 200)
		bit(root, "Cyl", Vector3.new(r * 0.12, r * 1.7, r * 1.7), CFrame.new(top) * UP, purple)
		bit(root, "Cyl", Vector3.new(r * 0.5, r * 1.0, r * 1.0), CFrame.new(top + Vector3.new(0, r * 0.3, 0)) * UP, purple)
		bit(root, "Cyl", Vector3.new(r * 0.5, r * 0.65, r * 0.65), CFrame.new(top + Vector3.new(0, r * 0.75, 0)) * UP, purple)
		bit(root, "Cyl", Vector3.new(r * 0.5, r * 0.3, r * 0.3), CFrame.new(top + Vector3.new(0, r * 1.2, 0)) * UP, purple)
		bit(root, "Ball", Vector3.new(r * 0.3, r * 0.3, r * 0.3), top + Vector3.new(0, r * 0.5, -r * 0.5), GOLD, Enum.Material.Neon)
	elseif on.Halo then
		bit(root, "Cyl", Vector3.new(r * 0.12, r * 1.3, r * 1.3), CFrame.new(top + Vector3.new(0, r * 0.6, 0)) * UP, GOLD, Enum.Material.Neon)
	elseif on["Reindeer Antlers"] then
		local brown = Color3.fromRGB(120, 80, 45)
		for _, side in { -1, 1 } do
			bit(root, "Block", Vector3.new(r * 0.16, r * 0.9, r * 0.16), CFrame.new(top + Vector3.new(side * r * 0.45, r * 0.35, 0)) * CFrame.Angles(0, 0, -side * math.rad(18)), brown)
			bit(root, "Block", Vector3.new(r * 0.14, r * 0.45, r * 0.14), CFrame.new(top + Vector3.new(side * r * 0.75, r * 0.6, 0)) * CFrame.Angles(0, 0, -side * math.rad(55)), brown)
			bit(root, "Block", Vector3.new(r * 0.14, r * 0.4, r * 0.14), CFrame.new(top + Vector3.new(side * r * 0.35, r * 0.75, 0)) * CFrame.Angles(0, 0, side * math.rad(35)), brown)
		end
		bit(root, "Ball", Vector3.new(r * 0.4, r * 0.4, r * 0.4), centre + Vector3.new(0, 0, -r * 1.0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	elseif on["Straw Hat"] then
		local straw = Color3.fromRGB(232, 200, 105)
		bit(root, "Cyl", Vector3.new(r * 0.12, r * 2.1, r * 2.1), CFrame.new(top + Vector3.new(0, -r * 0.05, 0)) * UP, straw, Enum.Material.Fabric)
		bit(root, "Cyl", Vector3.new(r * 0.2, r * 1.15, r * 1.15), CFrame.new(top + Vector3.new(0, r * 0.1, 0)) * UP, Color3.fromRGB(170, 50, 40))
		bit(root, "Cyl", Vector3.new(r * 0.6, r * 1.05, r * 1.05), CFrame.new(top + Vector3.new(0, r * 0.35, 0)) * UP, straw, Enum.Material.Fabric)
	elseif on["Alien Antennae"] then
		local green = Color3.fromRGB(120, 255, 120)
		for _, side in { -1, 1 } do
			bit(root, "Block", Vector3.new(r * 0.1, r * 0.8, r * 0.1), CFrame.new(top + Vector3.new(side * r * 0.4, r * 0.3, 0)) * CFrame.Angles(0, 0, -side * math.rad(15)), Color3.fromRGB(60, 160, 70))
			bit(root, "Ball", Vector3.new(r * 0.35, r * 0.35, r * 0.35), top + Vector3.new(side * r * 0.52, r * 0.75, 0), green, Enum.Material.Neon)
		end
	elseif on["Flower Crown"] then
		local petals = { Color3.fromRGB(255, 120, 170), Color3.fromRGB(255, 220, 90), Color3.fromRGB(170, 130, 255), Color3.fromRGB(255, 255, 255) }
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			bit(root, "Ball", Vector3.new(r * 0.32, r * 0.32, r * 0.32), top + Vector3.new(math.cos(a) * r * 0.6, -r * 0.12, math.sin(a) * r * 0.6), petals[i % #petals + 1])
		end
	end
	if on.Sunglasses then
		for _, side in { -1, 1 } do
			bit(root, "Cyl", Vector3.new(r * 0.12, r * 0.55, r * 0.55), CFrame.new(centre + Vector3.new(side * r * 0.38, r * 0.25, -r * 0.92)) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(20, 20, 25), Enum.Material.Glass)
		end
		bit(root, "Block", Vector3.new(r * 0.4, r * 0.08, r * 0.08), centre + Vector3.new(0, r * 0.3, -r * 0.95), Color3.fromRGB(20, 20, 25))
	end
	if on["Bow Tie"] then
		local red = Color3.fromRGB(215, 30, 40)
		for _, side in { -1, 1 } do
			bit(root, "Block", Vector3.new(r * 0.45, r * 0.4, r * 0.15), centre + Vector3.new(side * r * 0.3, -r * 0.85, -r * 0.8), red, Enum.Material.Fabric)
		end
		bit(root, "Ball", Vector3.new(r * 0.25, r * 0.25, r * 0.25), centre + Vector3.new(0, -r * 0.85, -r * 0.85), red)
	end
	if on["Winter Scarf"] then
		bit(root, "Cyl", Vector3.new(r * 0.35, r * 1.7, r * 1.7), CFrame.new(centre + Vector3.new(0, -r * 0.8, 0)) * UP, Color3.fromRGB(215, 30, 40), Enum.Material.Fabric)
		bit(root, "Block", Vector3.new(r * 0.4, r * 0.9, r * 0.15), centre + Vector3.new(r * 0.45, -r * 1.3, -r * 0.8), Color3.fromRGB(255, 255, 255), Enum.Material.Fabric)
	end
	if on.Cape then
		hangCape(root)
	end
end

function CosmeticsService.grantWear(player, name, quiet)
	local data = DataService.get(player)
	if not data or not Cosmetics.Wear[name] then
		return false
	end
	ensure(data)
	if data.wear[name] then
		return false
	end
	data.wear[name] = true
	data.wearOn[name] = true
	oneHat(data, name)
	PetService.refreshFollowers(player)
	if not quiet then
		notify(player, ("New pet outfit: %s! Switch it on or off in the Shop."):format(name), Color3.fromRGB(255, 215, 0), true)
	end
	onChanged(player)
	return true
end

function CosmeticsService.toggleWear(player, name)
	local data = DataService.get(player)
	if not data or typeof(name) ~= "string" then
		return
	end
	ensure(data)
	if not data.wear[name] then
		return
	end
	data.wearOn[name] = (not data.wearOn[name]) or nil
	if data.wearOn[name] then
		oneHat(data, name)
	end
	PetService.refreshFollowers(player)
	onChanged(player)
end

-- Meteor Shower looks -------------------------------------------------------
function CosmeticsService.grantMeteorLooks(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	ensure(data)
	for _, name in Cosmetics.MeteorOrder do
		data.meteorLooks[name] = true
	end
	data.meteorLook = Cosmetics.MeteorOrder[1]
	onChanged(player)
end

-- Tapping a look you own switches to it; tapping the one in use goes back to
-- ordinary meteors.
function CosmeticsService.setMeteorLook(player, name)
	local data = DataService.get(player)
	if not data or typeof(name) ~= "string" then
		return
	end
	ensure(data)
	if not data.meteorLooks[name] then
		return
	end
	data.meteorLook = data.meteorLook ~= name and name or nil
	onChanged(player)
end

function CosmeticsService.meteorLook(player)
	local data = DataService.get(player)
	return data and data.meteorLook and data.meteorLooks and data.meteorLooks[data.meteorLook] and data.meteorLook or nil
end

function CosmeticsService.view(player)
	local data = DataService.get(player)
	if not data then
		return { skins = {}, wear = {}, wearOn = {}, meteorLooks = {} }
	end
	ensure(data)
	return { skins = data.skins, skin = data.skin, wear = data.wear, wearOn = data.wearOn, meteorLooks = data.meteorLooks, meteorLook = data.meteorLook }
end

function CosmeticsService.removePlayer(player)
	local plot = PlotService.getPlot(player)
	if decor[player] then
		decor[player]:Destroy()
		decor[player] = nil
	end
	if plot then
		local base = plot.model.Base
		if base:GetAttribute("PlainSaved") then
			base.Color = base:GetAttribute("PlainColor")
			base.Material = Enum.Material[base:GetAttribute("PlainMaterial")]
		end
	end
end

function CosmeticsService.start(deps, plotService, petService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PlotService = plotService
	PetService = petService
	PetService.dress = CosmeticsService.dress
end

return CosmeticsService
