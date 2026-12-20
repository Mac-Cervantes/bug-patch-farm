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

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder on its end

-- Map facts (see World.lua / PlotService.lua).
local PLAZA = { x0 = -50, x1 = 50, z0 = -14, z1 = 40 }
local PLOT_RADIUS = 75
local PLOT_HALF_W = 18 -- plot slab is 36 x 47
local PLOT_HALF_D = 23.5
local FENCE_MARGIN = 1
local GATE_HALF = 6 -- half width of the gap in the front (+Z) fence
local POND = Vector3.new(128, 0, 74)
local POND_RADIUS = 18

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

	-- Spot for a small, low decoration inside the play area.
	local function lowSpotFree(x, z)
		return not inRect(x, z, PLAZA, 2.5) and not inPlotRect(x, z, 3) and not onPath(x, z, 1.5) and not nearPond(x, z, 4)
	end

	-- Spot for something tall enough to hide an attacker.
	local function tallSpotFree(x, z)
		return plotDistance(x, z) >= 62 and not inRect(x, z, PLAZA, 8) and not onPath(x, z, 3) and not nearPond(x, z, 5)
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
		Lighting.ExposureCompensation = -0.1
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
		bloom.Intensity = 0.3
		bloom.Size = 24
		bloom.Threshold = 1.7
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
		bloom.Intensity = 0.45
		bloom.Size = 28
		bloom.Threshold = 1.3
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
				if not inRect(x, z, PLAZA, 0.5) and not inPlotRect(x, z, FENCE_MARGIN + 0.8) then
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

		-- North plots (z = +65): their gates face away from the plaza, so a
		-- trunk path runs between them and a cross path joins both gates.
		local northGateZ = 65 + PLOT_HALF_D + FENCE_MARGIN -- fence line
		path(-4, 4, PLAZA.z1, northGateZ + 0.5)
		path(-37.5 - GATE_HALF, 37.5 + GATE_HALF, northGateZ + 0.5, northGateZ + 8.5)
		-- East / west plots: short path along the front of each plot.
		local sideZ = PLOT_HALF_D + FENCE_MARGIN + 0.5
		path(PLAZA.x1, 75 + GATE_HALF, sideZ, sideZ + 8)
		path(-75 - GATE_HALF, PLAZA.x0, sideZ, sideZ + 8)
		-- South plots (z = -65): straight from the back of the plaza.
		local southGateZ = -65 + PLOT_HALF_D + FENCE_MARGIN
		path(37.5 - 4, 37.5 + 4, southGateZ + 0.5, PLAZA.z0)
		path(-37.5 - 4, -37.5 + 4, southGateZ + 0.5, PLAZA.z0)
	end

	----------------------------------------------------------------------
	-- 3. Low wooden fence around every plot, gap at the front (+Z)
	----------------------------------------------------------------------
	do
		local fences = folder("Fences")
		local wood = isWinter and rgb(150, 112, 78) or rgb(168, 122, 76)
		local woodDark = isWinter and rgb(120, 88, 60) or rgb(132, 94, 58)
		local placedPosts = {}

		local function post(x, z, tall)
			local key = math.floor(x * 2 + 0.5) .. ":" .. math.floor(z * 2 + 0.5)
			if placedPosts[key] then
				return
			end
			placedPosts[key] = true
			local h = tall and 3.4 or 2.7
			part(fences, {
				Name = "Post",
				Size = Vector3.new(0.7, h, 0.7),
				Position = Vector3.new(x, h / 2, z),
				Color = woodDark,
				Material = Enum.Material.Wood,
				CastShadow = false,
			})
			if tall then
				ball(fences, Vector3.new(x, h + 0.3, z), 1, isWinter and rgb(245, 248, 255) or woodDark, isWinter and Enum.Material.Snow or Enum.Material.Wood, { Name = "PostCap", CastShadow = false })
			end
		end

		-- One straight, axis-aligned run of fence. gateStart / gateEnd make
		-- that end a taller gate post.
		local function run(x0, z0, x1, z1, gateStart, gateEnd)
			local dx, dz = x1 - x0, z1 - z0
			local length = math.abs(dx) + math.abs(dz)
			if length < 1 then
				return
			end
			local n = math.max(1, math.floor(length / 6 + 0.5))
			for i = 0, n do
				local t = i / n
				post(x0 + dx * t, z0 + dz * t, (i == 0 and gateStart) or (i == n and gateEnd))
			end
			for _, y in { 1.05, 2.05 } do
				part(fences, {
					Name = "Rail",
					Size = (dx ~= 0) and Vector3.new(length, 0.5, 0.28) or Vector3.new(0.28, 0.5, length),
					Position = Vector3.new((x0 + x1) / 2, y, (z0 + z1) / 2),
					Color = wood,
					Material = Enum.Material.WoodPlanks,
					CastShadow = false,
				})
			end
		end

		for _, c in plots do
			local hw = PLOT_HALF_W + FENCE_MARGIN
			local hd = PLOT_HALF_D + FENCE_MARGIN
			local left, right = c.X - hw, c.X + hw
			local back, front = c.Z - hd, c.Z + hd
			run(left, back, left, front)
			run(right, back, right, front)
			-- Front: two halves with the gate between them.
			run(left, front, c.X - GATE_HALF, front, false, true)
			run(c.X + GATE_HALF, front, right, front, true, false)
			-- Back: skip the stretch that would run along the plaza edge
			-- (the two north plots sit right behind the plaza and robot pads).
			if back > PLAZA.z0 - 2 and back < PLAZA.z1 + 2 and left < PLAZA.x1 + 2 and right > PLAZA.x0 - 2 then
				if left < PLAZA.x0 - 2 then
					run(left, back, PLAZA.x0 - 2, back)
				end
				if right > PLAZA.x1 + 2 then
					run(PLAZA.x1 + 2, back, right, back)
				end
			else
				run(left, back, right, back)
			end
		end
	end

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
			light.Brightness = 1.3
			light.Range = 22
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
			pillar(trees, at - Vector3.new(0, 0.5, 0), trunkH + 1, 1.7 * scale, rgb(104, 72, 48), Enum.Material.Wood, { Name = "Trunk", CanCollide = true })
			local green = pineColors[rng:NextInteger(1, #pineColors)]
			local tierH = 4.4 * scale
			local widths = { 11 * scale, 8 * scale, 5 * scale }
			local y = trunkH
			for i, w in widths do
				pillar(trees, at + Vector3.new(0, y, 0), tierH, w, shade(green, 0.05), Enum.Material.Grass, { Name = "PineTier" })
				-- Snow sitting on the tier; the tier above hides its middle.
				pillar(trees, at + Vector3.new(0, y + tierH - 0.15, 0), 0.55, w * 0.92, snow, Enum.Material.Snow, { Name = "PineSnow", CastShadow = false })
				y += tierH * 0.8
				if i == #widths then
					ball(trees, at + Vector3.new(0, y + tierH * 0.2 + 0.4, 0), w * 0.55, snow, Enum.Material.Snow, { Name = "PineSnow", CastShadow = false })
				end
			end
		end

		local function tryTree(x, z)
			if math.abs(x) > 172 or math.abs(z) > 172 or x * x + z * z < 142 * 142 then
				return false
			end
			if nearPond(x, z, 12) or plotDistance(x, z) < 64 then
				return false
			end
			for _, s in treeSpots do
				if (s.X - x) ^ 2 + (s.Z - z) ^ 2 < 11 * 11 then
					return false
				end
			end
			local at = Vector3.new(x, 0, z)
			table.insert(treeSpots, at)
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
		local extra, tries = 0, 0
		local wanted = isWinter and 22 or 28
		while extra < wanted and tries < 600 do
			tries += 1
			if tryTree(range(-172, 172), range(-172, 172)) then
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
		local placed, tries = 0, 0
		while placed < 38 and tries < 800 do
			tries += 1
			local a, r = range(0, math.pi * 2), range(98, 176)
			local x, z = math.cos(a) * r, math.sin(a) * r
			if math.abs(x) < 176 and math.abs(z) < 176 and tallSpotFree(x, z) and not nearTree(x, z, 5) then
				placed += 1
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
			if math.abs(x) < 178 and math.abs(z) < 178 and tallSpotFree(x, z) and not nearTree(x, z, 4) then
				placed += 1
				local s = range(2.6, 5.5)
				local h = s * range(0.5, 0.8)
				part(plants, {
					Name = "Rock",
					Size = Vector3.new(s, h, s * range(0.75, 1.2)),
					CFrame = CFrame.new(x, h * 0.3, z) * CFrame.Angles(range(-0.2, 0.2), range(0, math.pi), range(-0.2, 0.2)),
					Color = shade(isWinter and rgb(150, 156, 168) or rgb(130, 130, 126), 0.1),
					Material = Enum.Material.Rock,
					CanCollide = true,
				})
				if isWinter then
					part(plants, {
						Name = "RockSnow",
						Size = Vector3.new(s * 0.8, 0.5, s * 0.75),
						CFrame = CFrame.new(x, h * 0.8 + 0.1, z) * CFrame.Angles(0, range(0, math.pi), 0),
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
				local along = -180 + i * 60 + range(-10, 10)
				local out = range(205, 214)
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
		for _, along in { -190, -95, 0, 95, 190 } do
			mountain(along + range(-18, 18), 250 + range(-8, 8), false)
			mountain(along + range(-18, 18), -250 + range(-8, 8), false)
			mountain(250 + range(-8, 8), along + range(-18, 18), false)
			mountain(-250 + range(-8, 8), along + range(-18, 18), false)
		end
		for _, along in { -260, -130, 0, 130, 260 } do
			mountain(along + range(-25, 25), 340, true)
			mountain(along + range(-25, 25), -340, true)
			mountain(340, along + range(-25, 25), true)
			mountain(-340, along + range(-25, 25), true)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				mountain(sx * 255, sz * 255, false)
				mountain(sx * 335, sz * 335, true)
			end
		end
	end

	root.Parent = workspace
	return root
end

return Scenery
