-- Winter theme: runs for the whole month of December (UTC). Snowy ground,
-- falling snow, a Christmas tree with twinkling lights in the plaza, presents,
-- snowmen and string lights on the stalls. Everything is built in code and
-- lives in one folder, so the rest of the game is untouched in other months.

local WinterService = {}

local LIGHT_COLORS = {
	Color3.fromRGB(255, 50, 50),
	Color3.fromRGB(60, 220, 90),
	Color3.fromRGB(70, 140, 255),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(255, 110, 220),
}
local SNOW = Color3.fromRGB(240, 246, 255)

local folder
local bulbs = {} -- neon balls that twinkle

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

-- A cylinder standing upright (Roblox cylinders lie along X by default).
local function upright(position, height, diameter, color, material)
	return part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

local function bulb(position, index, size)
	local b = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size or 0.7, size or 0.7, size or 0.7),
		Position = position,
		Color = LIGHT_COLORS[(index - 1) % #LIGHT_COLORS + 1],
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
	})
	table.insert(bulbs, { part = b, index = index })
	return b
end

local function christmasTree(base)
	upright(base + Vector3.new(0, 1.5, 0), 3, 2.6, Color3.fromRGB(110, 70, 40), Enum.Material.Wood) -- trunk
	-- Tiers of green that get smaller toward the top, each with snow and lights.
	local tiers = 7
	local n = 0
	for i = 1, tiers do
		local y = 3 + (i - 1) * 3
		local diameter = 15 - (i - 1) * 2
		upright(base + Vector3.new(0, y + 1.2, 0), 2.6, diameter, Color3.fromRGB(30, 120 + i * 4, 60), Enum.Material.Grass)
		upright(base + Vector3.new(0, y + 2.6, 0), 0.3, diameter * 0.8, SNOW, Enum.Material.Snow).CanCollide = false
		local count = math.max(5, math.floor(diameter * 1.1))
		for k = 1, count do
			n += 1
			local angle = (k / count) * math.pi * 2 + i * 0.4
			bulb(base + Vector3.new(math.cos(angle) * diameter / 2, y + 0.6, math.sin(angle) * diameter / 2), n)
		end
	end
	-- Star on top.
	local top = base + Vector3.new(0, 3 + tiers * 3 + 1.5, 0)
	local star = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Position = top, Color = Color3.fromRGB(255, 225, 70), Material = Enum.Material.Neon, CanCollide = false })
	for _, rot in { 0, 45 } do
		part({ Size = Vector3.new(5, 0.8, 0.8), CFrame = CFrame.new(top) * CFrame.Angles(0, 0, math.rad(rot)), Color = Color3.fromRGB(255, 225, 70), Material = Enum.Material.Neon, CanCollide = false })
		part({ Size = Vector3.new(0.8, 5, 0.8), CFrame = CFrame.new(top) * CFrame.Angles(0, 0, math.rad(rot)), Color = Color3.fromRGB(255, 225, 70), Material = Enum.Material.Neon, CanCollide = false })
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 230, 140)
	glow.Brightness = 1.2
	glow.Range = 40
	glow.Parent = star
	-- Presents around the trunk.
	local wraps = { Color3.fromRGB(220, 40, 50), Color3.fromRGB(40, 150, 80), Color3.fromRGB(60, 110, 230), Color3.fromRGB(240, 200, 60), Color3.fromRGB(200, 80, 200), Color3.fromRGB(250, 250, 250) }
	for i, color in wraps do
		local angle = (i / #wraps) * math.pi * 2
		local s = 1.8 + (i % 3) * 0.5
		local at = base + Vector3.new(math.cos(angle) * 9.3, s / 2 + 0.2, math.sin(angle) * 9.3)
		part({ Size = Vector3.new(s, s, s), Position = at, Color = color })
		local ribbon = i % 2 == 0 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 215, 0)
		part({ Size = Vector3.new(s + 0.1, s + 0.1, s * 0.2), Position = at, Color = ribbon, CanCollide = false })
		part({ Size = Vector3.new(s * 0.2, s + 0.1, s + 0.1), Position = at, Color = ribbon, CanCollide = false })
	end
end

local function snowman(base)
	local y = 0
	for i, d in { 4, 3, 2.2 } do
		part({ Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), Position = base + Vector3.new(0, y + d / 2, 0), Color = SNOW, Material = Enum.Material.Snow })
		y += d * 0.8
		if i == 3 then
			local head = base + Vector3.new(0, y - d * 0.8 + d / 2, 0)
			part({ Size = Vector3.new(0.3, 0.3, 1.2), Position = head + Vector3.new(0, 0, 1.3), Color = Color3.fromRGB(255, 130, 20), CanCollide = false }) -- carrot nose
			for _, x in { -0.45, 0.45 } do
				part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.3, 0.3, 0.3), Position = head + Vector3.new(x, 0.35, 0.95), Color = Color3.fromRGB(20, 20, 20), CanCollide = false })
			end
			upright(head + Vector3.new(0, 1.05, 0), 0.25, 2.6, Color3.fromRGB(25, 25, 30)).CanCollide = false -- hat brim
			upright(head + Vector3.new(0, 1.8, 0), 1.4, 1.6, Color3.fromRGB(25, 25, 30)).CanCollide = false
			part({ Size = Vector3.new(2.5, 0.5, 2.5), Position = head + Vector3.new(0, -1, 0), Color = Color3.fromRGB(220, 40, 50), Material = Enum.Material.Fabric, CanCollide = false }) -- scarf
		end
	end
end

-- A sagging string of bulbs between two points.
local function lightString(from, to, count, startIndex)
	for i = 0, count do
		local t = i / count
		local sag = math.sin(t * math.pi) * 0.8
		bulb(from:Lerp(to, t) - Vector3.new(0, sag, 0), startIndex + i, 0.6)
	end
end

function WinterService.isWinter(unixTime)
	return tonumber(os.date("!%m", unixTime)) == 12
end

function WinterService.start()
	if not WinterService.isWinter(os.time()) then
		return false
	end
	folder = Instance.new("Folder")
	folder.Name = "Winter"
	folder.Parent = workspace

	-- Snow on the ground and on every garden's lawn.
	local ground = workspace:FindFirstChild("FarmGround")
	if ground then
		ground.Color = SNOW
		ground.Material = Enum.Material.Snow
	end
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in plots and plots:GetChildren() or {} do
		local base = plot:FindFirstChild("Base")
		if base then
			base.Color = Color3.fromRGB(225, 235, 248)
			base.Material = Enum.Material.Snow
		end
	end

	-- Falling snow over the whole map.
	local sky = part({ Name = "SnowSky", Size = Vector3.new(380, 1, 380), Position = Vector3.new(0, 70, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local flakes = Instance.new("ParticleEmitter")
	flakes.EmissionDirection = Enum.NormalId.Bottom
	flakes.Rate = 250 -- was 450: kinder to phones
	flakes.Lifetime = NumberRange.new(9, 11)
	flakes.Speed = NumberRange.new(6, 9)
	flakes.SpreadAngle = Vector2.new(8, 8)
	flakes.Size = NumberSequence.new(0.35)
	flakes.Color = ColorSequence.new(Color3.new(1, 1, 1))
	flakes.LightEmission = 0.4
	flakes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.9, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flakes.Rotation = NumberRange.new(0, 360)
	flakes.Parent = sky

	-- The tree stands in the middle of the plaza, in front of the vendors.
	christmasTree(Vector3.new(0, 0.2, 17))
	snowman(Vector3.new(-44, 0.2, 30))
	snowman(Vector3.new(44, 0.2, 30))

	-- String lights along the front of the two stalls and between the pet vendors.
	lightString(Vector3.new(-46.5, 9.6, 6), Vector3.new(-29.5, 9.6, 6), 12, 1)
	lightString(Vector3.new(29.5, 9.6, 6), Vector3.new(46.5, 9.6, 6), 12, 3)
	lightString(Vector3.new(-18, 11.9, -2.4), Vector3.new(-8, 11.9, -2.4), 8, 2) -- along the front of Rancher Roy's sign
	lightString(Vector3.new(4.5, 9.6, 6), Vector3.new(21.5, 9.6, 6), 12, 4) -- Boutique

	-- Twinkle: the colours march along the strings.
	task.spawn(function()
		local step = 0
		while true do
			step += 1
			for _, b in bulbs do
				b.part.Color = LIGHT_COLORS[(b.index + step - 1) % #LIGHT_COLORS + 1]
			end
			task.wait(0.7)
		end
	end)
	return true
end

return WinterService
