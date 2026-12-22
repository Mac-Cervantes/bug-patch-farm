-- Scenery: lighting and decoration built from plain parts (no asset IDs).
-- Call Scenery.build(isWinter) once, after the world, plots and winter
-- decorations exist. A seeded Random keeps the layout the same on every server.
--
-- Layout rules this file follows:
--   * tall things (trees, bushes, hills) stay at least ~62 studs from every
--     plot center so attackers are never hidden;
--   * everything inside the play area is CanCollide = false;
--   * nothing is placed on the plaza except lamp posts at its edges.

local Lighting = game:GetService("Lighting")

local Scenery = {}

local GameConfig = require(game:GetService("ReplicatedStorage").Shared.GameConfig)
local Decor = require(game:GetService("ReplicatedStorage").Shared.Decor)

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder on its end

-- Map facts (see World.lua / PlotService.lua).
local PLAZA = { x0 = -50, x1 = 50, z0 = -14, z1 = 40 }
local PLOT_RADIUS = GameConfig.PlotRadius
local PLOT_X = PLOT_RADIUS * math.cos(math.rad(60)) -- x of the four north / south gardens
local PLOT_Z = PLOT_RADIUS * math.sin(math.rad(60)) -- z of the north gardens
local PLOT_HALF_W = 18 -- plot slab is 36 x 47
local PLOT_HALF_D = 23.5
local FENCE_MARGIN = 1
local GATE_HALF = 6 -- half width of the gap in the front (+Z) fence
local POND = Vector3.new(GameConfig.Wilds.Pond.X, 0, GameConfig.Wilds.Pond.Z)
local POND_RADIUS = 18
-- Studs around each fixed place in the Wilds where no bush, rock or tree may
-- stand (campfire and its log seats, cabin, den, and so on). A new place in
-- GameConfig.Wilds.Sites gets SITE_CLEAR until it is listed here.
local SITE_CLEAR = 17
local SITE_CLEARS = { Den = 24, Garden = 21, Lookout = 24 }

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function plotCenters()
	local list = {}
	for i = 0, 5 do
		local a = math.rad(i * 60)
		table.insert(list, Vector3.new(math.cos(a) * PLOT_RADIUS, 0, math.sin(a) * PLOT_RADIUS))
	end
	return list
end

-- Trunks, bushes and rocks of the current map: { x, z, r }. The Wilds use
-- this so seeds and treasure never land inside one.
Scenery.solids = {}

function Scenery.build(isWinter: boolean)
	local old = workspace:FindFirstChild("Scenery")
	if old then
		old:Destroy()
	end

	local rng = Random.new(7)
	local root = Instance.new("Folder")
	root.Name = "Scenery"

	local function folder(name)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
		return f
	end

	-- Decorative part: anchored, never collides unless asked to.
	local function part(parent, props, className)
		local p = Instance.new(className or "Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
		for k, v in props do
			p[k] = v
		end
		p.Parent = parent
		return p
	end

	-- Upright cylinder whose bottom sits at `base`.
	local function pillar(parent, base, height, diameter, color, material, extra)
		local props = {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, diameter, diameter),
			CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * UPRIGHT,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
		}
		if extra then
			for k, v in extra do
				props[k] = v
			end
		end
		return part(parent, props)
	end

	local function ball(parent, center, diameter, color, material, extra)
		local props = {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(diameter, diameter, diameter),
			Position = center,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
		}
		if extra then
			for k, v in extra do
				props[k] = v
			end
		end
		return part(parent, props)
	end

	local function range(a, b)
		return rng:NextNumber(a, b)
	end

	local function shade(color, amount)
		-- Small random brightness change so repeated props don't look copied.
		local f = 1 + range(-amount, amount)
		return Color3.new(math.clamp(color.R * f, 0, 1), math.clamp(color.G * f, 0, 1), math.clamp(color.B * f, 0, 1))
	end

	local plots = plotCenters()

	-- Axis-aligned path rectangles {x0, x1, z0, z1}. Filled in by the path builder.
	local pathRects = {}

	local function inRect(x, z, r, pad)
		return x > r.x0 - pad and x < r.x1 + pad and z > r.z0 - pad and z < r.z1 + pad
	end

	local function onPath(x, z, pad)
		for _, r in pathRects do
			if inRect(x, z, r, pad) then
				return true
			end
		end
		return false
	end

	local function nearPond(x, z, pad)
		local dx, dz = x - POND.X, z - POND.Z
		return dx * dx + dz * dz < (POND_RADIUS + pad) ^ 2
	end

	local function plotDistance(x, z)
		local best = math.huge
		for _, c in plots do
			best = math.min(best, math.sqrt((x - c.X) ^ 2 + (z - c.Z) ^ 2))
		end
		return best
	end

	local function inPlotRect(x, z, pad)
		for _, c in plots do
			if math.abs(x - c.X) < PLOT_HALF_W + pad and math.abs(z - c.Z) < PLOT_HALF_D + pad then
				return true
			end
		end
		return false
	end

	-- The fenced backyard beside each garden (same sums as yardFrame in
	-- DecorService). Kept clear even while nobody owns decor yet.
	local backyards = {}
	for _, c in plots do
		local radial = c.Unit
		local side = Vector3.new(-radial.Z, 0, radial.X)
		local reach = math.abs(side.X) * PLOT_HALF_W + math.abs(side.Z) * PLOT_HALF_D
		local deep = Decor.Yard.Rows * Decor.Yard.Cell
		table.insert(backyards, {
			middle = c + side * (reach + Decor.Yard.Gap + deep / 2),
			side = side,
			radial = radial,
			halfDeep = deep / 2 + 1,
			halfWide = Decor.Yard.Columns * Decor.Yard.Cell / 2 + 1,
		})
	end
	local function inBackyard(x, z, pad)
		for _, yard in backyards do
			local away = Vector3.new(x, 0, z) - yard.middle
			if math.abs(away:Dot(yard.side)) < yard.halfDeep + pad and math.abs(away:Dot(yard.radial)) < yard.halfWide + pad then
				return true
			end
		end
		return false
	end

	-- True when something of radius r here would touch a place in the Wilds.
	local function nearSite(x, z, r)
		for key, site in GameConfig.Wilds.Sites do
			if (site.X - x) ^ 2 + (site.Z - z) ^ 2 < ((SITE_CLEARS[key] or SITE_CLEAR) + r) ^ 2 then
				return true
			end
		end
		return false
	end

	-- Everything solid placed so far, so the next thing never lands inside it.
	local solids = {}
	Scenery.solids = solids
	local function claim(x, z, r)
		table.insert(solids, { x = x, z = z, r = r })
	end
	local function touchesSolid(x, z, r)
		for _, s in solids do
			if (s.x - x) ^ 2 + (s.z - z) ^ 2 < (s.r + r) ^ 2 then
				return true
			end
		end
		return false
	end

	-- Spot for a small, low decoration inside the play area.
	local function lowSpotFree(x, z)
		return not nearSite(x, z, 0) and not inBackyard(x, z, 1) and not touchesSolid(x, z, 0.8) and not inRect(x, z, PLAZA, 2.5) and not inPlotRect(x, z, 3) and not onPath(x, z, 1.5) and not nearPond(x, z, 4)
	end

	-- Spot for something tall enough to hide an attacker.
	local function tallSpotFree(x, z)
		return plotDistance(x, z) >= 62 and not inBackyard(x, z, 4.5) and not inRect(x, z, PLAZA, 8) and not onPath(x, z, 3) and not nearPond(x, z, 5)
	end

	----------------------------------------------------------------------
	-- 1. Lighting
	----------------------------------------------------------------------
	local function effect(className, name)
		local e = Lighting:FindFirstChild(name)
		if not e or not e:IsA(className) then
			if e then
				e:Destroy()
			end
			e = Instance.new(className)
			e.Name = name
			e.Parent = Lighting
		end
		return e
	end

	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 32
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.5

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	local color = effect("ColorCorrectionEffect", "SceneryColor")
	local bloom = effect("BloomEffect", "SceneryBloom")
	local rays = effect("SunRaysEffect", "ScenerySunRays")

	if isWinter then
		-- Cool and crisp; a little dimmer so the white snow doesn't glare.
		Lighting.Brightness = 1.9
		Lighting.ExposureCompensation = -0.3
		Lighting.Ambient = rgb(105, 115, 135)
		Lighting.OutdoorAmbient = rgb(140, 150, 170)
		Lighting.ColorShift_Top = rgb(225, 235, 255)
		Lighting.ColorShift_Bottom = rgb(190, 205, 230)
		atmosphere.Density = 0.32
		atmosphere.Offset = 0.15
		atmosphere.Color = rgb(215, 228, 245)
		atmosphere.Decay = rgb(150, 170, 200)
		atmosphere.Glare = 0.1
		atmosphere.Haze = 1.8
		color.Brightness = 0
		color.Contrast = 0.06
		color.Saturation = 0.12
		color.TintColor = rgb(234, 241, 255)
		bloom.Intensity = 0.1 -- only a faint glow: phones were washing out
		bloom.Size = 18
		bloom.Threshold = 2.4
		rays.Intensity = 0.05
		rays.Spread = 0.7
	else
		Lighting.Brightness = 2.4
		Lighting.ExposureCompensation = 0
		Lighting.Ambient = rgb(110, 110, 120)
		Lighting.OutdoorAmbient = rgb(150, 150, 150)
		Lighting.ColorShift_Top = rgb(255, 240, 210)
		Lighting.ColorShift_Bottom = rgb(200, 215, 235)
		atmosphere.Density = 0.28
		atmosphere.Offset = 0.1
		atmosphere.Color = rgb(199, 220, 255)
		atmosphere.Decay = rgb(120, 150, 190)
		atmosphere.Glare = 0.15
		atmosphere.Haze = 1.2
		color.Brightness = 0.02
		color.Contrast = 0.08
		color.Saturation = 0.2
		color.TintColor = rgb(255, 250, 242)
		bloom.Intensity = 0.18
		bloom.Size = 20
		bloom.Threshold = 2
		rays.Intensity = 0.08
		rays.Spread = 0.6
	end

	-- Clouds: a few puffy clusters high above the map.
	do
		local clouds = folder("Clouds")
		local white = isWinter and rgb(232, 238, 248) or rgb(255, 255, 255)
		for i = 1, 9 do
			local a = (i / 9) * math.pi * 2 + range(-0.3, 0.3)
			local r = range(60, 250)
			local center = Vector3.new(math.cos(a) * r, range(150, 195), math.sin(a) * r)
			local yaw = range(0, math.pi)
			local dir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
			local big = range(38, 56)
			local puffs = rng:NextInteger(3, 4)
			for j = 1, puffs do
				local t = (j - (puffs + 1) / 2)
				local d = big * (1 - math.abs(t) * 0.22) * range(0.85, 1.05)
				ball(clouds, center + dir * (t * big * 0.55) + Vector3.new(0, range(-3, 3) - (big - d) * 0.3, range(-5, 5)), d, white, Enum.Material.SmoothPlastic, {
					Transparency = 0.12,
					CastShadow = false,
					CanQuery = false,
				})
			end
		end
	end

	----------------------------------------------------------------------
	-- 2. Paths from the plaza to each garden gate
	----------------------------------------------------------------------
	do
		local paths = folder("Paths")
		local dirt = isWinter and rgb(176, 178, 186) or rgb(178, 142, 96)
		local dirtMaterial = isWinter and Enum.Material.Slate or Enum.Material.Ground
		local stone = isWinter and rgb(140, 146, 158) or rgb(150, 148, 140)

		local function path(x0, x1, z0, z1)
			local rect = { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
			table.insert(pathRects, rect)
			local w, d = x1 - x0, z1 - z0
			part(paths, {
				Name = "Path",
				Size = Vector3.new(w, 0.14, d),
				Position = Vector3.new((x0 + x1) / 2, 0.06, (z0 + z1) / 2),
				Color = dirt,
				Material = dirtMaterial,
				CastShadow = false,
			})
			-- Flat stepping stones scattered along it.
			local count = math.max(3, math.floor(math.max(w, d) / 7))
			for _ = 1, count do
				local size = range(1.8, 3.2)
				local x = range(x0 + 1.8, x1 - 1.8)
				local z = range(z0 + 1.8, z1 - 1.8)
				pillar(paths, Vector3.new(x, 0, z), 0.2 + range(0, 0.04), size, shade(stone, 0.08), Enum.Material.Slate, { Name = "Stone", CastShadow = false })
			end
			-- Pebbles hugging the long edges.
			local edgeCount = math.max(2, math.floor(math.max(w, d) / 10))
			for _ = 1, edgeCount do
				local s = range(0.7, 1.3)
				local x, z
				if w >= d then
					x = range(x0, x1)
					z = (rng:NextInteger(0, 1) == 0) and (z0 - 0.4) or (z1 + 0.4)
				else
					z = range(z0, z1)
					x = (rng:NextInteger(0, 1) == 0) and (x0 - 0.4) or (x1 + 0.4)
				end
				if not inRect(x, z, PLAZA, 0.5) and not inPlotRect(x, z, FENCE_MARGIN + 0.8) and not inBackyard(x, z, 1) then
					part(paths, {
						Name = "Pebble",
						Size = Vector3.new(s, s * 0.6, s * range(0.8, 1.2)),
						CFrame = CFrame.new(x, s * 0.15, z) * CFrame.Angles(range(-0.3, 0.3), range(0, math.pi), range(-0.3, 0.3)),
						Color = shade(stone, 0.12),
						Material = Enum.Material.Slate,
						CastShadow = false,
					})
				end
			end
		end

		-- North plots (z = +PLOT_Z): their gates face away from the plaza. A
		-- street runs along the front of the plaza, and a lane leaves each end,
		-- goes round the garden and turns in at its gate. (A backyard fills
		-- the middle ground between these two gardens, so no path goes there.)
		local northGateZ = PLOT_Z + PLOT_HALF_D + FENCE_MARGIN -- fence line
		local streetEnd = PLAZA.z1 + 7
		path(-28.5, 78, PLAZA.z1, streetEnd)
		path(-28.5, -23, streetEnd, northGateZ + 0.5)
		path(-PLOT_X - GATE_HALF, -23, northGateZ + 0.5, northGateZ + 8.5)
		path(72.5, 78, streetEnd, northGateZ + 0.5)
		path(PLOT_X - GATE_HALF, 78, northGateZ + 0.5, northGateZ + 8.5)
		-- East / west plots: short path along the front of each plot.
		local sideZ = PLOT_HALF_D + FENCE_MARGIN + 0.5
		path(PLAZA.x1, PLOT_RADIUS + GATE_HALF, sideZ, sideZ + 7)
		path(-PLOT_RADIUS - GATE_HALF, PLAZA.x0, sideZ, sideZ + 7)
		-- South plots (z = -PLOT_Z): straight from the back of the plaza.
		local southGateZ = -PLOT_Z + PLOT_HALF_D + FENCE_MARGIN
		path(PLOT_X - 4, PLOT_X + 4, southGateZ + 0.5, PLAZA.z0)
		path(-PLOT_X - 4, -PLOT_X + 4, southGateZ + 0.5, PLAZA.z0)
	end

	----------------------------------------------------------------------
	-- 3. (The decorative plot fences were removed: each garden now has its
	--    own defence fence from FenceService, and two fences looked cluttered.)
	----------------------------------------------------------------------

	----------------------------------------------------------------------
	-- 4. Lamp posts around the plaza edge
	----------------------------------------------------------------------
	do
		local lamps = folder("Lamps")
		local iron = rgb(48, 52, 60)
		local glow = rgb(255, 222, 150)
		local spots = {
			{ -49, -13 }, { 49, -13 }, { -49, 13 }, { 49, 13 }, { -49, 39 }, { 49, 39 },
			{ -12, 39 }, { 12, 39 }, { -25.5, -13 }, { 25.5, -13 }, { 0, -13 },
		}
		for _, s in spots do
			local base = Vector3.new(s[1], 0.2, s[2])
			pillar(lamps, base, 0.7, 1.9, iron, Enum.Material.Metal, { Name = "LampBase", CastShadow = false })
			pillar(lamps, base, 9.2, 0.5, iron, Enum.Material.Metal, { Name = "LampPole" })
			local lantern = part(lamps, {
				Name = "Lantern",
				Size = Vector3.new(1.4, 1.6, 1.4),
				Position = base + Vector3.new(0, 10, 0),
				Color = glow,
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
			part(lamps, {
				Name = "LampCap",
				Size = Vector3.new(2.2, 0.4, 2.2),
				Position = base + Vector3.new(0, 11, 0),
				Color = iron,
				Material = Enum.Material.Metal,
				CastShadow = false,
			})
			ball(lamps, base + Vector3.new(0, 11.45, 0), 0.7, isWinter and rgb(245, 248, 255) or iron, isWinter and Enum.Material.Snow or Enum.Material.Metal, { Name = "LampTop", CastShadow = false })
			if isWinter then
				part(lamps, {
					Name = "LampSnow",
					Size = Vector3.new(2.3, 0.3, 2.3),
					Position = base + Vector3.new(0, 11.3, 0),
					Color = rgb(245, 248, 255),
					Material = Enum.Material.Snow,
					CastShadow = false,
				})
			end
			local light = Instance.new("PointLight")
			light.Color = glow
			light.Brightness = 0.7
			light.Range = 18
			light.Shadows = false
			light.Parent = lantern
		end
	end

	----------------------------------------------------------------------
	-- 5. Pond with a wooden dock (north-east, outside the play area)
	----------------------------------------------------------------------
	do
		local pond = folder("Pond")
		local rimColor = isWinter and rgb(150, 160, 176) or rgb(222, 200, 150)
		pillar(pond, POND, 0.2, POND_RADIUS * 2 + 6, rimColor, isWinter and Enum.Material.Slate or Enum.Material.Sand, { Name = "Shore", CastShadow = false })
		pillar(pond, POND, 0.36, POND_RADIUS * 2, isWinter and rgb(190, 225, 245) or rgb(70, 160, 225), isWinter and Enum.Material.Ice or Enum.Material.SmoothPlastic, {
			Name = "Water",
			Transparency = isWinter and 0.1 or 0.2,
			Reflectance = isWinter and 0.15 or 0.25,
			CastShadow = false,
		})

		-- Rocks around the rim, leaving the dock side (west) open.
		for i = 1, 11 do
			local a = (i / 11) * math.pi * 2 + range(-0.15, 0.15)
			if math.abs(a - math.pi) > 0.45 then
				local s = range(2, 4.2)
				local r = POND_RADIUS + range(0.5, 2.5)
				part(pond, {
					Name = "PondRock",
					Size = Vector3.new(s, s * range(0.55, 0.8), s * range(0.8, 1.2)),
					CFrame = CFrame.new(POND.X + math.cos(a) * r, s * 0.2, POND.Z + math.sin(a) * r) * CFrame.Angles(range(-0.25, 0.25), range(0, math.pi), range(-0.25, 0.25)),
					Color = shade(isWinter and rgb(150, 156, 168) or rgb(128, 128, 124), 0.1),
					Material = Enum.Material.Rock,
					CanCollide = true,
				})
			end
		end

		-- Dock: runs east from the west shore out over the water.
		local dockStart = POND.X - POND_RADIUS - 3
		local plankColor = rgb(170, 124, 78)
		for i = 0, 7 do
			part(pond, {
				Name = "DockPlank",
				Size = Vector3.new(1.9, 0.4, 5),
				Position = Vector3.new(dockStart + 1 + i * 2, 1.0, POND.Z),
				Color = shade(plankColor, 0.08),
				Material = Enum.Material.WoodPlanks,
				CanCollide = true,
			})
		end
		part(pond, { -- step up from the grass
			Name = "DockStep",
			Size = Vector3.new(1.6, 0.6, 4),
			Position = Vector3.new(dockStart - 0.8, 0.3, POND.Z),
			Color = rgb(140, 100, 62),
			Material = Enum.Material.WoodPlanks,
			CanCollide = true,
		})
		for _, x in { dockStart + 1, dockStart + 8, dockStart + 15 } do
			for _, dz in { -2.4, 2.4 } do
				pillar(pond, Vector3.new(x, -0.5, POND.Z + dz), 2.6, 0.7, rgb(120, 84, 52), Enum.Material.Wood, { Name = "DockPost", CastShadow = false })
			end
		end

		if isWinter then
			-- A few snow piles on the ice.
			for _ = 1, 4 do
				local a, r = range(-1.2, 1.2), range(3, POND_RADIUS - 4)
				ball(pond, Vector3.new(POND.X + math.cos(a) * r, 0, POND.Z + math.sin(a) * r), range(2.5, 4.5), rgb(245, 248, 255), Enum.Material.Snow, { Name = "SnowPile", CastShadow = false })
			end
		else
			-- Lily pads and reeds.
			for _ = 1, 6 do
				local a, r = range(-1.6, 1.6), range(4, POND_RADIUS - 3)
				local at = Vector3.new(POND.X + math.cos(a) * r, 0.34, POND.Z + math.sin(a) * r)
				pillar(pond, at, 0.1, range(1.8, 2.8), shade(rgb(70, 170, 80), 0.1), Enum.Material.SmoothPlastic, { Name = "LilyPad", CastShadow = false })
			end
			for _ = 1, 8 do
				local a = range(-2.2, 2.2)
				local r = POND_RADIUS - range(0.5, 2)
				local at = Vector3.new(POND.X + math.cos(a) * r, 0, POND.Z + math.sin(a) * r)
				local h = range(3, 4.6)
				pillar(pond, at, h, 0.22, rgb(90, 150, 70), Enum.Material.Grass, { Name = "Reed", CastShadow = false })
				pillar(pond, at + Vector3.new(0, h - 0.2, 0), 1, 0.45, rgb(110, 72, 44), Enum.Material.Fabric, { Name = "ReedTop", CastShadow = false })
			end
		end
	end

	----------------------------------------------------------------------
	-- 6. Tree ring outside the play area
	----------------------------------------------------------------------
	local treeSpots = {}
	do
		local trees = folder("Trees")
		local snow = rgb(245, 248, 255)
		local leafColors = { rgb(76, 168, 72), rgb(92, 184, 78), rgb(62, 150, 70), rgb(110, 190, 84) }
		local pineColors = { rgb(38, 110, 70), rgb(46, 122, 78), rgb(32, 98, 66) }

		local function summerTree(at)
			local h = range(9, 15)
			local d = range(1.7, 2.6)
			pillar(trees, at - Vector3.new(0, 0.5, 0), h + 0.5, d, shade(rgb(122, 84, 52), 0.1), Enum.Material.Wood, { Name = "Trunk", CanCollide = true })
			local leaf = leafColors[rng:NextInteger(1, #leafColors)]
			local crown = range(10, 14)
			local top = at + Vector3.new(0, h + crown * 0.3, 0)
			ball(trees, top, crown, shade(leaf, 0.06), Enum.Material.Grass, { Name = "Leaves" })
			local a = range(0, math.pi * 2)
			for i = 0, 1 do
				local side = crown * range(0.6, 0.78)
				local dir = Vector3.new(math.cos(a + i * math.pi * range(0.8, 1.2)), 0, math.sin(a + i * math.pi * range(0.8, 1.2)))
				ball(trees, top + dir * (crown * 0.36) + Vector3.new(0, range(-crown * 0.22, crown * 0.12), 0), side, shade(leaf, 0.1), Enum.Material.Grass, { Name = "Leaves" })
			end
		end

		local function winterPine(at)
			local scale = range(0.85, 1.35)
			local trunkH = 4 * scale
			pillar(trees, at - Vector3.new(0, 0.5, 0), trunkH + 1, 1.7 * scale, rgb(104, 72, 48), Enum.Material.Wood, { Name = "Trunk", CanCollide = true, CastShadow = false })
			local green = pineColors[rng:NextInteger(1, #pineColors)]
			local tierH = 4.4 * scale
			local widths = { 11 * scale, 8 * scale, 5 * scale }
			local y = trunkH
			for i, w in widths do
				pillar(trees, at + Vector3.new(0, y, 0), tierH, w, shade(green, 0.05), Enum.Material.Grass, { Name = "PineTier", CastShadow = i == 1 }) -- the widest tier's shadow covers the rest
				-- Snow sitting on the tier; the tier above hides its middle.
				pillar(trees, at + Vector3.new(0, y + tierH - 0.15, 0), 0.55, w * 0.92, snow, Enum.Material.Snow, { Name = "PineSnow", CastShadow = false })
				y += tierH * 0.8
				if i == #widths then
					ball(trees, at + Vector3.new(0, y + tierH * 0.2 + 0.4, 0), w * 0.55, snow, Enum.Material.Snow, { Name = "PineSnow", CastShadow = false })
				end
			end
		end

		local function tryTree(x, z)
			-- The woods start just behind the gardens and are thick all the way out.
			if math.abs(x) > 197 or math.abs(z) > 197 or x * x + z * z < 127 * 127 then
				return false
			end
			if nearPond(x, z, 12) or plotDistance(x, z) < 38 or inBackyard(x, z, isWinter and 6 or 3) or onPath(x, z, isWinter and 6 or 3) then -- pine branches hang low
				return false
			end
			if nearSite(x, z, 0) then -- clearings for the campfires, cabin, den and crashed UFO
				return false
			end
			for _, s in treeSpots do
				if (s.X - x) ^ 2 + (s.Z - z) ^ 2 < 9 * 9 then
					return false
				end
			end
			local at = Vector3.new(x, 0, z)
			table.insert(treeSpots, at)
			claim(x, z, 1.5)
			if isWinter then
				winterPine(at)
			else
				summerTree(at)
			end
			return true
		end

		-- An even ring first, then extra trees filling the map corners.
		local ringCount = isWinter and 44 or 50
		for i = 1, ringCount do
			local a = (i / ringCount) * math.pi * 2 + range(-0.04, 0.04)
			local r = range(143, 170)
			tryTree(math.cos(a) * r, math.sin(a) * r)
		end
		-- A second ring right behind the gardens, so the woods surround them.
		for i = 1, 46 do
			local a = (i / 46) * math.pi * 2 + range(-0.05, 0.05)
			local r = range(128, 144)
			tryTree(math.cos(a) * r, math.sin(a) * r)
		end
		local extra, tries = 0, 0
		local wanted = isWinter and 60 or 64
		while extra < wanted and tries < 1500 do
			tries += 1
			if tryTree(range(-197, 197), range(-197, 197)) then
				extra += 1
			end
		end
	end

	local function nearTree(x, z, pad)
		for _, s in treeSpots do
			if (s.X - x) ^ 2 + (s.Z - z) ^ 2 < pad * pad then
				return true
			end
		end
		return false
	end

	----------------------------------------------------------------------
	-- 7. Bushes, rocks and flowers
	----------------------------------------------------------------------
	do
		local plants = folder("Plants")
		local snow = rgb(245, 248, 255)

		-- Bushes sit in the outer band, well away from the plots.
		local bushRadius = isWinter and 2.6 or 4.4 -- summer bushes have a second ball at the side
		local placed, tries = 0, 0
		while placed < 38 and tries < 800 do
			tries += 1
			local a, r = range(0, math.pi * 2), range(98, 176)
			local x, z = math.cos(a) * r, math.sin(a) * r
			if math.abs(x) < 176 and math.abs(z) < 176 and tallSpotFree(x, z) and not nearTree(x, z, 5) and not nearSite(x, z, bushRadius) and not touchesSolid(x, z, bushRadius) then
				placed += 1
				claim(x, z, bushRadius)
				local d = range(3.2, 5.2)
				local green = isWinter and shade(rgb(52, 120, 76), 0.08) or shade(rgb(70, 160, 66), 0.1)
				ball(plants, Vector3.new(x, d * 0.3, z), d, green, Enum.Material.Grass, { Name = "Bush" })
				if isWinter then
					ball(plants, Vector3.new(x, d * 0.52, z), d * 0.82, snow, Enum.Material.Snow, { Name = "BushSnow", CastShadow = false })
				else
					local b = range(0, math.pi * 2)
					ball(plants, Vector3.new(x + math.cos(b) * d * 0.5, d * 0.2, z + math.sin(b) * d * 0.5), d * 0.7, shade(green, 0.08), Enum.Material.Grass, { Name = "Bush", CastShadow = false })
					if rng:NextInteger(1, 3) == 1 then
						-- A few berries.
						ball(plants, Vector3.new(x + math.cos(b + 2) * d * 0.42, d * 0.55, z + math.sin(b + 2) * d * 0.42), 0.6, rgb(230, 60, 80), Enum.Material.SmoothPlastic, { Name = "Berry", CastShadow = false })
					end
				end
			end
		end

		-- Bigger rocks in the outer band.
		placed, tries = 0, 0
		while placed < 22 and tries < 600 do
			tries += 1
			local a, r = range(0, math.pi * 2), range(100, 178)
			local x, z = math.cos(a) * r, math.sin(a) * r
			if math.abs(x) < 178 and math.abs(z) < 178 and tallSpotFree(x, z) and not nearTree(x, z, 4) and not nearSite(x, z, 4) and not touchesSolid(x, z, 4) then
				placed += 1
				claim(x, z, 4)
				local s = range(2.6, 5.5)
				local h = s * range(0.5, 0.8)
				local depth = s * range(0.75, 1.2)
				local lying = CFrame.new(x, h * 0.3, z) * CFrame.Angles(range(-0.2, 0.2), range(0, math.pi), range(-0.2, 0.2))
				part(plants, {
					Name = "Rock",
					Size = Vector3.new(s, h, depth),
					CFrame = lying,
					Color = shade(isWinter and rgb(150, 156, 168) or rgb(130, 130, 126), 0.1),
					Material = Enum.Material.Rock,
					CanCollide = true,
				})
				if isWinter then
					part(plants, {
						Name = "RockSnow",
						Size = Vector3.new(s * 0.85, 0.5, depth * 0.85),
						CFrame = lying * CFrame.new(0, h / 2 + 0.1, 0), -- lies flat on the rock, turned and tilted with it
						Color = snow,
						Material = Enum.Material.Snow,
						CastShadow = false,
					})
				end
			end
		end

		-- Small pebbles inside the play area (walk straight through them).
		placed, tries = 0, 0
		while placed < 24 and tries < 400 do
			tries += 1
			local x, z = range(-120, 120), range(-120, 120)
			if lowSpotFree(x, z) then
				placed += 1
				local s = range(0.8, 1.6)
				part(plants, {
					Name = "Pebble",
					Size = Vector3.new(s, s * 0.6, s * range(0.8, 1.2)),
					CFrame = CFrame.new(x, s * 0.15, z) * CFrame.Angles(range(-0.3, 0.3), range(0, math.pi), range(-0.3, 0.3)),
					Color = shade(isWinter and rgb(160, 166, 178) or rgb(140, 138, 132), 0.12),
					Material = Enum.Material.Slate,
					CastShadow = false,
				})
			end
		end

		-- Flowers (summer only): small clusters, mostly just outside the fences.
		if not isWinter then
			local petals = { rgb(255, 95, 120), rgb(255, 200, 60), rgb(190, 120, 255), rgb(255, 255, 255), rgb(255, 150, 60), rgb(110, 180, 255) }
			local function flower(x, z, petal)
				local h = range(1, 1.7)
				pillar(plants, Vector3.new(x, 0, z), h, 0.16, rgb(70, 150, 60), Enum.Material.SmoothPlastic, { Name = "Stem", CastShadow = false })
				ball(plants, Vector3.new(x, h + 0.25, z), 0.85, petal, Enum.Material.SmoothPlastic, { Name = "Flower", CastShadow = false })
				ball(plants, Vector3.new(x, h + 0.55, z), 0.42, rgb(255, 225, 70), Enum.Material.SmoothPlastic, { Name = "FlowerCenter", CastShadow = false })
			end
			local clusters = 0
			tries = 0
			while clusters < 22 and tries < 600 do
				tries += 1
				local x, z
				if tries % 3 ~= 0 then
					-- Hug the outside of a random plot's fence.
					local c = plots[rng:NextInteger(1, #plots)]
					local hw = PLOT_HALF_W + FENCE_MARGIN + range(1.2, 6)
					local hd = PLOT_HALF_D + FENCE_MARGIN + range(1.2, 6)
					if rng:NextInteger(0, 1) == 0 then
						x = c.X + ((rng:NextInteger(0, 1) == 0) and -hw or hw)
						z = c.Z + range(-hd, hd)
					else
						x = c.X + range(-hw, hw)
						z = c.Z + ((rng:NextInteger(0, 1) == 0) and -hd or hd)
					end
				else
					local a, r = range(0, math.pi * 2), range(55, 138)
					x, z = math.cos(a) * r, math.sin(a) * r
				end
				if lowSpotFree(x, z) then
					clusters += 1
					local petal = petals[rng:NextInteger(1, #petals)]
					for _ = 1, 3 do
						local fx, fz = x + range(-1.8, 1.8), z + range(-1.8, 1.8)
						if lowSpotFree(fx, fz) then
							flower(fx, fz, petal)
						end
					end
				end
			end
		end
	end

	----------------------------------------------------------------------
	-- 8. Backdrop: rolling hills at the map edge, mountains behind them
	----------------------------------------------------------------------
	do
		local backdrop = folder("Backdrop")
		local snow = rgb(245, 248, 255)

		-- Hills: big half-buried balls straddling the edge of the ground.
		local function hill(x, z)
			local d = range(52, 78)
			local hillColor = isWinter and shade(rgb(236, 241, 250), 0.03) or shade(rgb(96, 172, 78), 0.1)
			ball(backdrop, Vector3.new(x, -d * 0.28, z), d, hillColor, isWinter and Enum.Material.Snow or Enum.Material.Grass, { Name = "Hill", CanCollide = true })
		end
		for side = 1, 4 do
			for i = 0, 6 do
				local along = -207 + i * 69 + range(-10, 10)
				local out = range(232, 241)
				if side == 1 then
					hill(along, out)
				elseif side == 2 then
					hill(along, -out)
				elseif side == 3 then
					hill(out, along)
				else
					hill(-out, along)
				end
			end
		end

		-- Mountains: soft, rounded peaks. Each one is a tall egg shape (a part
		-- with a sphere mesh, half sunk in the ground) with smaller shoulders
		-- leaning on it and a snow cap hugging the top. A second, paler row
		-- stands further back so the range looks deep instead of flat.
		local function egg(name, centre, width, height, depth, eggColor)
			local p = part(backdrop, {
				Name = name,
				Size = Vector3.new(width, height * 2, depth),
				CFrame = CFrame.new(centre) * CFrame.Angles(0, range(0, math.pi), 0),
				Color = eggColor,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CastShadow = false,
			})
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			return p
		end
		local function peak(x, z, width, height, rock)
			-- Keep the foot of every peak outside the woods, or trees end up inside it.
			local reach = width / 2 + 200
			if math.abs(x) >= math.abs(z) then
				x = math.sign(x) * math.max(math.abs(x), reach)
			else
				z = math.sign(z) * math.max(math.abs(z), reach)
			end
			local depth = width * range(0.8, 1)
			egg("Mountain", Vector3.new(x, -4, z), width, height, depth, rock)
			-- Snow cap: sits near the top and is a touch wider than the rock there.
			local capShare = isWinter and range(0.5, 0.6) or range(0.3, 0.4) -- how much of the height is snowy
			local capHeight = height * capShare
			local y = height - capHeight -- where the snow line is
			local radiusShare = math.sqrt(math.max(0.05, 1 - (y / height) ^ 2))
			egg("MountainSnow", Vector3.new(x, -4 + y, z), width * radiusShare * 1.12, capHeight * 1.04, depth * radiusShare * 1.12, snow)
		end
		local function mountain(x, z, far)
			local rock = isWinter and rgb(150, 164, 186) or rgb(104, 124, 132)
			if far then
				rock = rock:Lerp(rgb(190, 210, 235), 0.45) -- distant peaks fade toward the sky
			end
			rock = shade(rock, 0.06)
			local width = range(110, 150) * (far and 1.25 or 1)
			local height = range(70, 105) * (far and 1.45 or 1)
			peak(x, z, width, height, rock)
			-- Shoulders: lower bumps on each side so no two mountains match.
			for _, side in { -1, 1 } do
				if range(0, 1) < 0.8 then
					local angle = range(0, math.pi * 2)
					local reach = width * range(0.3, 0.45)
					peak(x + math.cos(angle) * reach, z + math.sin(angle) * reach * side, width * range(0.5, 0.7), height * range(0.45, 0.7), shade(rock, 0.05))
				end
			end
		end
		for _, along in { -215, -108, 0, 108, 215 } do
			mountain(along + range(-18, 18), 280 + range(-8, 8), false)
			mountain(along + range(-18, 18), -280 + range(-8, 8), false)
			mountain(280 + range(-8, 8), along + range(-18, 18), false)
			mountain(-280 + range(-8, 8), along + range(-18, 18), false)
		end
		for _, along in { -290, -145, 0, 145, 290 } do
			mountain(along + range(-25, 25), 372, true)
			mountain(along + range(-25, 25), -372, true)
			mountain(372, along + range(-25, 25), true)
			mountain(-372, along + range(-25, 25), true)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				mountain(sx * 285, sz * 285, false)
				mountain(sx * 367, sz * 367, true)
			end
		end
	end

	root.Parent = workspace
	return root
end

return Scenery
