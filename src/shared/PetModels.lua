--!nonstrict
-- Builds a little animal model for each pet out of plain parts.
--
--   PetModels.build(petName, shiny) -> BasePart
--
-- The returned root is an anchored ball at the origin, facing -Z. Every other
-- piece is a child of the root, welded to it, so setting the root's CFrame
-- moves the whole pet. Each pet is a short recipe (see RECIPES) put together
-- from shared helpers: ears, snout, tail, wings, horns, mane, stripes...

local Pets = require(script.Parent.Pets)
local AttackerModels = require(script.Parent.AttackerModels)
local Bugs = require(script.Parent.Bugs)

local PetModels = {}

local V = Vector3.new
local PI = math.pi
local SIDES = { -1, 1 }

local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(20, 20, 24)
local SHINY_GOLD = Color3.fromRGB(255, 215, 90)

local NAMED = {
	white = Color3.fromRGB(250, 250, 250),
	black = Color3.fromRGB(30, 30, 35),
	pink = Color3.fromRGB(255, 165, 185),
	gold = Color3.fromRGB(255, 200, 50),
	orange = Color3.fromRGB(255, 150, 40),
	yellow = Color3.fromRGB(255, 225, 70),
	red = Color3.fromRGB(225, 50, 50),
	blue = Color3.fromRGB(60, 130, 240),
	cyan = Color3.fromRGB(150, 230, 255),
	purple = Color3.fromRGB(170, 90, 230),
	cream = Color3.fromRGB(255, 238, 210),
	tan = Color3.fromRGB(215, 170, 120),
	brown = Color3.fromRGB(110, 75, 50),
	grey = Color3.fromRGB(150, 150, 160),
	silver = Color3.fromRGB(205, 210, 220),
	green = Color3.fromRGB(80, 200, 90),
}

local MATERIALS = {
	Neon = Enum.Material.Neon,
	Metal = Enum.Material.Metal,
	Glass = Enum.Material.Glass,
	Ice = Enum.Material.Ice,
	Fabric = Enum.Material.Fabric,
	Wood = Enum.Material.Wood,
}

-- Low-level pieces ----------------------------------------------------------

-- Turns "dark" / "pink" / a Color3 into the final colour for this pet.
local function col(ctx, spec)
	local c
	if type(spec) == "string" then
		c = ctx.palette[spec] or NAMED[spec] or ctx.palette.main
	else
		c = spec or ctx.palette.main
	end
	if ctx.shiny then
		c = c:Lerp(SHINY_GOLD, 0.2):Lerp(WHITE, 0.12)
	end
	return c
end

-- cf is relative to the root. color is a final Color3.
local function piece(ctx, shape, size, cf, color, material, transparency)
	local p
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
		if shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		elseif shape == "Cylinder" then
			p.Shape = Enum.PartType.Cylinder
		else
			p.Shape = Enum.PartType.Block
		end
	end
	p.Name = "Bit"
	p.Size = size
	p.Color = color
	p.Material = (material and MATERIALS[material]) or Enum.Material.SmoothPlastic
	if transparency then
		p.Transparency = transparency
	end
	if ctx.shiny and not material then
		p.Reflectance = 0.12
	end
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if math.max(size.X, size.Y, size.Z) < 0.6 then
		p.CastShadow = false
	end
	p.CFrame = ctx.root.CFrame * cf
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = ctx.root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = ctx.root
	ctx.count += 1
	return p
end

local function ball(ctx, size, pos, color, material, transparency)
	return piece(ctx, "Ball", V(size, size, size), CFrame.new(pos), color, material, transparency)
end

local function upFor(dir)
	if math.abs(dir.Unit.Y) > 0.9 then
		return V(0, 0, 1)
	end
	return V(0, 1, 0)
end

-- A cylinder running from p1 to p2.
local function rod(ctx, p1, p2, thick, color, material, transparency)
	local dir = p2 - p1
	local cf = CFrame.lookAt((p1 + p2) / 2, p2, upFor(dir)) * CFrame.Angles(0, PI / 2, 0)
	return piece(ctx, "Cylinder", V(dir.Magnitude, thick, thick), cf, color, material, transparency)
end

-- A flat block running from p1 to p2. For upright slabs the width runs along
-- X; for the rest the width is the sideways direction and thick is "up".
local function slab(ctx, p1, p2, width, thick, color, material, transparency)
	local dir = p2 - p1
	local cf = CFrame.lookAt((p1 + p2) / 2, p2, upFor(dir))
	return piece(ctx, "Block", V(width, thick, dir.Magnitude), cf, color, material, transparency)
end

-- A flat disc facing along Z (front/back).
local function discZ(ctx, diameter, thick, pos, color, material)
	return piece(ctx, "Cylinder", V(thick, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, PI / 2, 0), color, material)
end

-- Face ------------------------------------------------------------------------

local function eye(ctx, center, radius, dir, size, patch)
	local d = dir.Unit
	local pos = center + d * (radius - size * 0.2)
	if patch then
		ball(ctx, size * 1.6, center + d * (radius - size * 0.62), col(ctx, patch))
	end
	ball(ctx, size, pos, WHITE)
	local pupilAt = pos + d * (size * 0.24)
	ball(ctx, size * 0.62, pupilAt, BLACK)
	ball(ctx, size * 0.22, pupilAt + d * (size * 0.26) + V(size * 0.1, size * 0.12, 0), WHITE, "Neon")
end

local function eyes(ctx, o)
	local c, r = ctx.fc, ctx.fr
	if o.bulge then
		-- Frog style: eyes sit in bumps on top of the head.
		for _, s in SIDES do
			local bc = c + V(s * r * 0.5, r * 0.78, -r * 0.35)
			ball(ctx, r * 0.78, bc, col(ctx, "main"))
			eye(ctx, bc, r * 0.39, V(s * 0.15, 0.1, -1), r * 0.5)
		end
		return
	end
	local size = r * (o.size or 0.44)
	for _, s in SIDES do
		eye(ctx, c, r, V(s * (o.spread or 0.42), o.up or 0.18, -1), size, o.patch)
	end
end

local function ears(ctx, o)
	local kind = o[1]
	local c, r = ctx.fc, ctx.fr
	local color = col(ctx, o.color or "main")
	local inner = o.inner and col(ctx, o.inner)
	local k = o.size or 1
	for _, s in SIDES do
		if kind == "long" then
			local base = c + V(s * r * 0.4, r * 0.75, 0.05)
			local tip = base + V(s * 0.15, 1.2 * k, 0.12)
			slab(ctx, base, tip, 0.36, 0.16, color)
			if inner then
				slab(ctx, base + V(0, 0.15, -0.07), tip + V(0, -0.15, -0.07), 0.18, 0.08, inner)
			end
		elseif kind == "pointy" or kind == "tuft" then
			local h = (kind == "tuft" and 0.42 or 0.6) * k
			local w = (kind == "tuft" and 0.3 or 0.48) * k
			local tilt = kind == "tuft" and 0.5 or 0.2
			local out = kind == "tuft" and 0.62 or 0.5
			local cf = CFrame.new(c + V(s * r * out, r * 0.8 + h * 0.4, 0.05))
				* CFrame.Angles(0, 0, -s * tilt)
				* CFrame.Angles(0, s * PI / 2, 0)
			piece(ctx, "Wedge", V(0.16, h, w), cf, color)
		elseif kind == "round" then
			local d = r * 0.7 * k
			local at = c + V(s * r * (o.out or 0.72), r * (o.up or 0.72), 0.05)
			discZ(ctx, d, 0.16, at, color)
			if inner then
				discZ(ctx, d * 0.6, 0.08, at + V(0, 0, -0.07), inner)
			end
		elseif kind == "floppy" then
			slab(ctx, c + V(s * r * 0.78, r * 0.55, 0), c + V(s * (r + 0.28), -r * 0.4 * k, 0.05), 0.45, 0.16, color)
		elseif kind == "horse" then
			local base = c + V(s * r * 0.45, r * 0.78, 0.1)
			slab(ctx, base, base + V(s * 0.1, 0.5 * k, 0), 0.24, 0.12, color)
		end
	end
end

local function snout(ctx, o)
	local kind = o[1]
	local c, r = ctx.fc, ctx.fr
	if kind == "muzzle" then
		local m = r * (o.size or 0.75)
		local at = c + V(0, -r * 0.25, -r * 0.78)
		ball(ctx, m, at, col(ctx, o.color or "light"))
		ball(ctx, math.max(0.16, m * 0.34), at + V(0, m * 0.2, -m * 0.42), col(ctx, o.nose or "black"))
	elseif kind == "long" then
		local at = c + V(0, -r * 0.3, -r * 0.95)
		piece(ctx, "Cylinder", V(r * 0.95, r * 0.85, r * 0.85), CFrame.new(at) * CFrame.Angles(0, PI / 2, 0), col(ctx, o.color or "light"))
		for _, s in SIDES do
			ball(ctx, 0.12, at + V(s * r * 0.2, r * 0.08, -r * 0.47), col(ctx, "black"))
		end
	elseif kind == "pig" then
		local at = c + V(0, -r * 0.15, -r * 0.97)
		discZ(ctx, r * 0.7, 0.24, at, col(ctx, o.color or "mid"))
		for _, s in SIDES do
			ball(ctx, 0.12, at + V(s * r * 0.14, 0, -0.1), col(ctx, "dark"))
		end
	elseif kind == "beak" or kind == "hook" or kind == "big" then
		local w, h, l = 0.36, 0.26, 0.42
		if kind == "hook" then
			w, h, l = 0.34, 0.36, 0.45
		elseif kind == "big" then
			w, h, l = 0.42, 0.55, 1.15
		end
		local cf = CFrame.new(c + V(0, -r * (o.down or 0.12), -(r + l * 0.38)))
		if kind ~= "beak" then
			cf = cf * CFrame.Angles(0, 0, PI) -- flat on top, curving down to the tip
		end
		piece(ctx, "Wedge", V(w, h, l), cf, col(ctx, o.color or "orange"))
	end
end

local function tusks(ctx, o)
	local c, r = ctx.fc, ctx.fr
	for _, s in SIDES do
		local top = c + V(s * r * 0.24, -r * 0.45, -r * 0.85)
		rod(ctx, top, top + V(0, -0.65, -0.08), 0.14, col(ctx, o.color or "white"))
	end
end

local function horn(ctx, o)
	local kind = o[1]
	local c, r = ctx.fc, ctx.fr
	local color = col(ctx, o.color or "cream")
	if kind == "unicorn" then
		local dir = V(0, 1, -0.45).Unit
		local base = c + V(0, r * 0.85, -r * 0.4)
		rod(ctx, base, base + dir * 0.5, 0.22, color, o.material)
		rod(ctx, base + dir * 0.5, base + dir * 0.95, 0.12, color, o.material)
		return
	end
	for _, s in SIDES do
		if kind == "pair" then
			local base = c + V(s * r * 0.42, r * 0.8, 0.05)
			local tip = base + V(s * (o.out or 0.15), o.len or 0.5, o.back or 0.2)
			rod(ctx, base, tip, o.thick or 0.17, color, o.material)
			if o.curl then
				rod(ctx, tip, tip + V(s * 0.12, 0.08, 0.38), (o.thick or 0.17) * 0.8, color, o.material)
			end
		elseif kind == "antlers" then
			local base = c + V(s * r * 0.35, r * 0.85, 0.1)
			local tip = base + V(s * 0.4, 0.8, 0.1)
			rod(ctx, base, tip, 0.13, color, o.material)
			local mid = (base + tip) / 2
			rod(ctx, mid, mid + V(s * 0.32, 0.28, -0.22), 0.1, color, o.material)
			if o.points == 2 then
				local high = base + (tip - base) * 0.8
				rod(ctx, high, high + V(-s * 0.12, 0.34, 0.22), 0.09, color, o.material)
			end
		end
	end
end

local function antennae(ctx, o)
	local c, r = ctx.fc, ctx.fr
	for _, s in SIDES do
		local base = c + V(s * r * 0.3, r * 0.8, -r * 0.3)
		local tip = base + V(s * 0.25, 0.6, -0.3)
		rod(ctx, base, tip, 0.08, col(ctx, o.color or "black"))
		if o.tips ~= false then
			ball(ctx, 0.17, tip, col(ctx, o.tip or o.color or "black"))
		end
	end
end

local function crown(ctx, o)
	local c, r = ctx.fc, ctx.fr
	local gold = col(ctx, o.color or "gold")
	local at = c + V(0, r + 0.04, 0)
	piece(ctx, "Cylinder", V(0.2, r * 0.75, r * 0.75), CFrame.new(at) * CFrame.Angles(0, 0, PI / 2), gold, "Metal")
	for _, p in { V(0, 0.2, -r * 0.3), V(-r * 0.27, 0.2, r * 0.15), V(r * 0.27, 0.2, r * 0.15) } do
		piece(ctx, "Block", V(0.16, 0.16, 0.16), CFrame.new(at + p) * CFrame.Angles(0, 0, PI / 4), gold, "Metal")
	end
end

-- Line of hair from the top of the head down the back of the neck.
local function strip(ctx, from, to, width, thick, colors)
	local n = #colors
	for i, c in colors do
		slab(ctx, from + (to - from) * ((i - 1) / n), from + (to - from) * (i / n), width, thick, col(ctx, c))
	end
end

local function mane(ctx, o)
	local c, r = ctx.fc, ctx.fr
	local colors = o.colors or { o.color or "dark" }
	strip(ctx, c + V(0, r * 0.98, -r * 0.1), c + V(0, -r * 0.45, r * 1.0), 0.32, 0.3, colors)
	ball(ctx, 0.38, c + V(0, r * 0.95, -r * 0.4), col(ctx, colors[1]))
end

-- Body ------------------------------------------------------------------------

local function neck(ctx, o)
	rod(ctx, V(0, ctx.br * 0.4, -ctx.br * 0.55), ctx.fc, o.thick or 0.8, col(ctx, o.color or "main"))
end

local function collar(ctx, o)
	if not ctx.hasHead then
		return
	end
	local d = ctx.fc.Magnitude
	local u = ctx.fc.Unit
	local a = (d * d + ctx.br * ctx.br - ctx.fr * ctx.fr) / (2 * d)
	local ring = math.sqrt(math.max(0.05, ctx.br * ctx.br - a * a))
	local mid = u * a
	rod(ctx, mid - u * 0.1, mid + u * 0.1, ring * 2 + 0.2, col(ctx, o.color or "red"))
	local down = V(0, -1, -1)
	local w = (down - u * u:Dot(down)).Unit
	ball(ctx, 0.24, mid + w * (ring + 0.14), col(ctx, o.tag or "gold"), "Metal")
end

local function belly(ctx, o)
	local br = ctx.br
	ball(ctx, br * (o.size or 1.5), o.pos or V(0, -br * 0.2, -br * 0.38), col(ctx, o.color or "light"))
end

-- Bands around the body (bee stripes, tiger stripes, beetle armour).
local function stripes(ctx, o)
	local br = ctx.br
	for _, z in o.at or { 0.05, 0.55 } do
		local zz = z * br
		discZ(ctx, 2 * math.sqrt(br * br - zz * zz) + 0.03, o.thick or 0.24, V(0, 0, zz), col(ctx, o.color or "dark"), o.material)
	end
end

-- Round marks on the body surface: spots, patches, wool, stars.
local function spots(ctx, o)
	local br = ctx.br
	for _, dir in o.dirs do
		ball(ctx, o.size or 0.36, dir.Unit * (br - (o.depth or 0.08)), col(ctx, o.color or "dark"), o.material)
	end
end

-- Things sticking out of the body: hedgehog spines, back fins, crystals.
local function spikes(ctx, o)
	local br = ctx.br
	for _, dir in o.dirs do
		local u = dir.Unit
		rod(ctx, u * (br - 0.1), u * (br + (o.len or 0.35)), o.thick or 0.2, col(ctx, o.color or "dark"), o.material)
	end
end

-- Ladybug / beetle wing cases: a line down the middle of the back.
local function shell(ctx, o)
	local d = ctx.br * 2 + 0.03
	piece(ctx, "Cylinder", V(0.07, d, d), CFrame.new(0, 0, 0), col(ctx, o.color or "black"))
end

local function legs(ctx, o)
	local kind = o[1]
	local br = ctx.br
	if kind == "four" or kind == "back" then
		local color = col(ctx, o.color or "mid")
		for _, s in SIDES do
			for _, z in (kind == "four" and { -0.5, 0.5 } or { 0.5 }) do
				rod(ctx, V(s * br * 0.5, -br * 0.55, z * br), V(s * br * 0.5, -br * 1.28, z * br), o.thick or 0.4, color)
			end
		end
	elseif kind == "bird" then
		for _, s in SIDES do
			piece(ctx, "Block", V(0.36, 0.12, 0.55), CFrame.new(s * br * 0.35, -br * 0.98, -br * 0.2), col(ctx, o.color or "orange"))
		end
	elseif kind == "bug" then
		local color = col(ctx, o.color or "black")
		for _, s in SIDES do
			for _, z in (o.count == 4 and { -0.35, 0.35 } or { -0.5, 0, 0.5 }) do
				rod(ctx, V(s * br * 0.6, -br * 0.5, z * br), V(s * (br + 0.2), -br - 0.15, z * br * 1.3), 0.1, color)
			end
		end
	elseif kind == "flippers" then
		local color = col(ctx, o.color or "dark")
		for _, s in SIDES do
			slab(ctx, V(s * br * 0.75, -br * 0.6, -br * 0.3), V(s * (br + 0.55), -br * 0.95, -br * 0.05), 0.55, 0.14, color)
		end
	end
end

local function tail(ctx, o)
	local kind = o[1]
	local br = ctx.br
	if kind == "puff" then
		ball(ctx, o.size or 0.6, V(0, 0.05, br * 0.98), col(ctx, o.color or "light"))
	elseif kind == "short" then
		ball(ctx, 0.42, V(0, 0.25, br * 0.97), col(ctx, o.color or "light"))
	elseif kind == "thin" then
		rod(ctx, V(0, -0.2, br * 0.9), V(0, 0.5, br + 0.95), 0.1, col(ctx, o.color or "pink"))
	elseif kind == "wag" then
		local tip = V(0, 0.75, br + 0.55)
		rod(ctx, V(0, 0, br * 0.9), tip, o.thick or 0.2, col(ctx, o.color or "main"))
		if o.tip then
			ball(ctx, 0.36, tip, col(ctx, o.tip))
		end
	elseif kind == "bushy" then
		ball(ctx, 0.85, V(0, 0.3, br + 0.2), col(ctx, o.color or "main"))
		ball(ctx, 0.6, V(0, 0.62, br + 0.55), col(ctx, o.tip or "white"))
	elseif kind == "curly" then
		local tip = V(0.15, 0.4, br + 0.25)
		rod(ctx, V(0, 0.1, br * 0.95), tip, 0.12, col(ctx, o.color or "mid"))
		ball(ctx, 0.24, tip + V(-0.12, 0.1, 0.05), col(ctx, o.color or "mid"))
	elseif kind == "horse" then
		strip(ctx, V(0, 0.35, br * 0.9), V(0, -0.8, br + 0.45), 0.35, 0.3, o.colors or { o.color or "dark" })
	elseif kind == "feather" then
		slab(ctx, V(0, -0.1, br * 0.85), V(0, 0.15, br + (o.len or 0.75)), 0.7, 0.1, col(ctx, o.color or "dark"))
	elseif kind == "fan" then
		local colors = o.colors or { "orange", "yellow", "orange" }
		for i, k in { -1, 0, 1 } do
			slab(ctx, V(k * 0.15, 0, br * 0.85), V(k * 0.7, 0.35 + (k == 0 and 0.2 or 0), br + 1.05), 0.4, 0.1, col(ctx, colors[i]), o.material)
		end
	elseif kind == "dragon" then
		local mid = V(0, -0.25, br + 0.6)
		local tip = V(0, 0.05, br + 1.2)
		rod(ctx, V(0, -0.2, br * 0.8), mid, 0.45, col(ctx, o.color or "main"))
		rod(ctx, mid, tip, 0.28, col(ctx, o.color or "main"))
		if o.tip then
			ball(ctx, 0.38, tip, col(ctx, o.tip), o.material)
		end
	elseif kind == "nine" then
		for _, k in { -1, 0, 1 } do
			ball(ctx, 0.7, V(k * 0.6, 0.45, br + 0.15), col(ctx, o.color or "main"))
			ball(ctx, 0.48, V(k * 0.85, 0.8, br + 0.42), col(ctx, o.tip or "white"), o.material)
		end
	elseif kind == "stinger" then
		rod(ctx, V(0, -0.1, br * 0.9), V(0, -0.2, br + 0.42), 0.16, col(ctx, o.color or "black"))
	elseif kind == "flukes" then
		for _, s in SIDES do
			slab(ctx, V(0, -br * 0.45, br * 0.8), V(s * 0.45, -br * 0.6, br + 0.75), 0.4, 0.14, col(ctx, o.color or "dark"))
		end
	end
end

local function wings(ctx, o)
	local kind = o[1]
	local br = ctx.br
	local color = col(ctx, o.color or "dark")
	for _, s in SIDES do
		if kind == "bug" then
			slab(ctx, V(s * 0.25, br * 0.75, 0), V(s * (br + 0.4), br + 0.3, br * 0.9), 0.75, 0.05, col(ctx, o.color or "cyan"), "Glass", 0.45)
		elseif kind == "dragonfly" then
			for _, z in { -0.5, 0.55 } do
				slab(ctx, V(s * 0.25, br * 0.55, 0), V(s * (br + 1.4), br * 0.8 + 0.3, z), 0.45, 0.05, col(ctx, o.color or "cyan"), "Glass", 0.45)
			end
		elseif kind == "folded" then
			slab(ctx, V(s * br * 0.97, 0.35, -0.2), V(s * br * 1.05, -0.35, br * 0.75), 0.16, 0.8, color, o.material)
		elseif kind == "tiny" then
			slab(ctx, V(s * br * 0.98, 0.15, -0.1), V(s * (br + 0.18), -0.35, 0.3), 0.14, 0.5, color, o.material)
		elseif kind == "spread" then
			local elbow = V(s * (br + 1.1), 0.95, 0.45)
			slab(ctx, V(s * br * 0.8, 0.35, 0.1), elbow, 0.85, 0.12, color, o.material)
			slab(ctx, elbow, V(s * (br + 1.7), 0.75, 0.85), 0.6, 0.1, col(ctx, o.tip or "light"), o.material)
		end
	end
end

-- One-off bits listed in a recipe:
--   { "ball", size, pos, color, material }
--   { "rod", from, to, thick, color, material }
--   { "slab", from, to, width, thick, color, material, transparency }
--   { "block", sizeVector, pos, color, material }
-- With head = true, positions are measured from the head centre in head radii.
local function extras(ctx, list)
	for _, e in list do
		local function at(p)
			if e.head then
				return ctx.fc + p * ctx.fr
			end
			return p
		end
		local kind = e[1]
		if kind == "ball" then
			ball(ctx, e[2], at(e[3]), col(ctx, e[4]), e[5])
		elseif kind == "rod" then
			rod(ctx, at(e[2]), at(e[3]), e[4], col(ctx, e[5]), e[6])
		elseif kind == "slab" then
			slab(ctx, at(e[2]), at(e[3]), e[4], e[5], col(ctx, e[6]), e[7], e[8])
		elseif kind == "block" then
			piece(ctx, "Block", e[2], CFrame.new(at(e[3])), col(ctx, e[4]), e[5])
		end
	end
end

-- Recipes ---------------------------------------------------------------------

-- Head presets: { diameter, up, forward(-Z is negative) }
local HEAD_QUAD = { 1.5, 0.75, -0.75 }
local HEAD_BIRD = { 1.25, 0.95, -0.35 }
local HEAD_BUG = { 1.2, 0.15, -1.0 }
local FOUR = { "four" }
local BIRD_FEET = { "bird" }

local BACK_SPINES = { V(0, 1, 0.1), V(0.55, 0.8, 0.3), V(-0.55, 0.8, 0.3), V(0, 0.75, 0.75), V(0.6, 0.45, 0.75), V(-0.6, 0.45, 0.75), V(0, 0.2, 1) }

local RECIPES = {
	-- Garden
	["Bunny"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "long", inner = "pink" },
		snout = { "muzzle", size = 0.55, color = "white", nose = "pink" },
		tail = { "puff", color = "white" },
	},
	["Frog"] = {
		eyes = { bulge = true },
		belly = { size = 1.6, color = "light", pos = V(0, -0.3, -0.25) },
		extras = {
			{ "block", V(0.7, 0.06, 0.2), V(0, -0.1, -0.9), "dark" },
			{ "ball", 0.85, V(0.85, -0.45, 0.35), "main" },
			{ "ball", 0.85, V(-0.85, -0.45, 0.35), "main" },
			{ "block", V(0.5, 0.12, 0.7), V(0.95, -0.95, 0), "mid" },
			{ "block", V(0.5, 0.12, 0.7), V(-0.95, -0.95, 0), "mid" },
			{ "block", V(0.35, 0.12, 0.5), V(0.45, -0.95, -0.75), "mid" },
			{ "block", V(0.35, 0.12, 0.5), V(-0.45, -0.95, -0.75), "mid" },
		},
	},
	["Chick"] = {
		eyes = { up = 0.3 },
		snout = { "beak" },
		wings = { "tiny", color = "mid" },
		legs = BIRD_FEET,
		tail = { "feather", color = "mid", len = 0.35 },
		extras = { { "rod", V(0, 0.95, 0), V(0.1, 1.35, 0.15), 0.14, "mid" } },
	},
	["Mouse"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "round", inner = "pink", size = 1.35, out = 0.8, up = 0.8 },
		snout = { "muzzle", size = 0.55, nose = "pink" },
		tail = { "thin" },
	},
	["Bee"] = {
		head = HEAD_BUG, headColor = "black",
		stripes = { color = "black" },
		wings = { "bug" },
		antennae = {},
		tail = { "stinger" },
	},
	["Puppy"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "floppy", color = "dark" },
		snout = { "muzzle", color = "light" },
		tail = { "wag" },
		collar = { color = "blue" },
		extras = { { "ball", 0.5, V(0.45, 0.45, -0.72), "dark", head = true } },
	},
	["Golden Bee"] = {
		head = HEAD_BUG, headColor = "brown",
		stripes = { color = "brown" },
		wings = { "bug", color = "yellow" },
		antennae = { color = "brown", tip = "gold" },
		tail = { "stinger", color = "brown" },
		crown = {},
	},
	-- Farm
	["Piglet"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "pointy", color = "mid", size = 0.8 },
		snout = { "pig" },
		tail = { "curly" },
	},
	["Lamb"] = {
		head = HEAD_QUAD, headColor = "tan", legs = { "four", color = "tan", thick = 0.32 },
		ears = { "floppy", color = "tan", size = 0.7 },
		snout = { "muzzle", size = 0.55, color = "cream", nose = "pink" },
		spots = { color = "white", size = 0.9, depth = 0.15, dirs = { V(0.7, 0.7, 0.2), V(-0.7, 0.7, 0.2), V(0, 0.8, 0.7), V(0.8, 0, 0.6), V(-0.8, 0, 0.6) } },
		tail = { "puff", size = 0.5, color = "white" },
		extras = { { "ball", 0.8, V(0, 0.8, 0.1), "white", head = true } },
	},
	["Calf"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "floppy", size = 0.5 },
		snout = { "muzzle", size = 0.9, color = "pink", nose = "dark" },
		horn = { "pair", len = 0.3, out = 0.12, back = 0 },
		spots = { color = "white", size = 0.9, depth = 0.3, dirs = { V(0.8, 0.5, 0.3), V(-0.6, 0.6, 0.7), V(0.2, 0.9, -0.1) } },
		tail = { "wag", thick = 0.12, tip = "dark" },
	},
	["Goat"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "floppy", size = 0.6, color = "mid" },
		snout = { "muzzle", size = 0.65, nose = "pink" },
		horn = { "pair", curl = true, color = "grey", len = 0.45 },
		tail = { "short" },
		extras = { { "rod", V(0, -0.75, -0.6), V(0, -1.35, -0.7), 0.2, "white", head = true } },
	},
	["Horse"] = {
		head = HEAD_QUAD, legs = { "four", color = "dark" },
		ears = { "horse" },
		snout = { "long", color = "mid" },
		mane = { color = "black" },
		tail = { "horse", color = "black" },
		extras = { { "ball", 0.3, V(0, 0.45, -0.88), "white", head = true } },
	},
	["Llama"] = {
		head = { 1.2, 1.7, -0.8 }, legs = FOUR,
		neck = { thick = 0.85 },
		ears = { "horse", size = 1.2 },
		snout = { "muzzle", size = 0.75, color = "white", nose = "brown" },
		tail = { "short", color = "white" },
		extras = { { "ball", 0.7, V(0, 0.85, 0.05), "white", head = true } },
	},
	["Rainbow Pony"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "horse" },
		snout = { "long", color = "light" },
		mane = { colors = { "red", "yellow", "cyan" } },
		tail = { "horse", colors = { "red", "yellow", "cyan" } },
	},
	-- Forest
	["Fox"] = {
		head = HEAD_QUAD, legs = { "four", color = "brown" },
		ears = { "pointy" },
		snout = { "muzzle", color = "white" },
		belly = { color = "white", size = 1.3 },
		tail = { "bushy" },
	},
	["Raccoon"] = {
		head = HEAD_QUAD, legs = { "four", color = "dark" },
		eyes = { patch = "black" },
		ears = { "pointy", size = 0.75 },
		snout = { "muzzle", size = 0.6, color = "white" },
		tail = { "bushy", tip = "black" },
		extras = { { "ball", 0.75, V(0, 0.48, 1.4), "black" } },
	},
	["Hedgehog"] = {
		head = HEAD_QUAD, headColor = "cream", legs = { "four", color = "cream", thick = 0.3 },
		ears = { "round", color = "tan", size = 0.6 },
		snout = { "muzzle", size = 0.55, color = "cream" },
		spikes = { dirs = BACK_SPINES, len = 0.4, thick = 0.24 },
	},
	["Owl"] = {
		eyes = { size = 0.5, up = 0.35, patch = "cream" },
		ears = { "tuft", color = "dark" },
		snout = { "hook", down = -0.05 },
		wings = { "folded" },
		belly = { size = 1.5, color = "light", pos = V(0, -0.4, -0.35) },
		tail = { "feather", len = 0.4 },
		legs = BIRD_FEET,
	},
	["Deer"] = {
		head = HEAD_QUAD, legs = { "four", thick = 0.3 },
		ears = { "horse", size = 0.9 },
		snout = { "muzzle", size = 0.65, color = "cream" },
		horn = { "antlers", color = "brown" },
		spots = { color = "cream", size = 0.3, dirs = { V(0.5, 0.8, 0.3), V(-0.5, 0.8, 0.4), V(0, 0.9, 0.7) } },
		tail = { "short", color = "white" },
	},
	["Wolf"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "pointy", color = "dark" },
		snout = { "muzzle", size = 0.8, color = "light" },
		belly = { color = "light", size = 1.3 },
		tail = { "bushy", tip = "light" },
	},
	["Wolf Pup"] = {
		body = 1.7, head = HEAD_QUAD, legs = FOUR,
		ears = { "pointy", color = "dark" },
		snout = { "muzzle", size = 0.6, color = "light" },
		belly = { color = "light", size = 1.2 },
		tail = { "bushy", tip = "light" },
	},
	["Silver Stag"] = {
		head = HEAD_QUAD, legs = { "four", thick = 0.3 },
		ears = { "horse", size = 0.9 },
		snout = { "muzzle", size = 0.65, color = "white" },
		horn = { "antlers", points = 2, color = "silver", material = "Metal" },
		tail = { "short", color = "white" },
		extras = { { "ball", 0.26, V(0, 0.55, -0.82), "cyan", "Neon", head = true } },
	},
	-- Jungle
	["Monkey"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "round", inner = "tan", out = 0.95, up = 0.15 },
		snout = { "muzzle", size = 0.8, color = "tan", nose = "brown" },
		tail = { "wag", thick = 0.14, tip = "main" },
		extras = { { "ball", 1.15, V(0, 0.1, -0.3), "tan", head = true } },
	},
	["Parrot"] = {
		head = HEAD_BIRD,
		snout = { "hook", color = "cream" },
		wings = { "spread", color = "main", tip = "blue" },
		belly = { size = 1.4, color = "yellow", pos = V(0, -0.35, -0.35) },
		tail = { "feather", color = "red", len = 1.0 },
		legs = { "bird", color = "grey" },
		extras = { { "rod", V(0, 0.9, 0), V(0, 1.4, 0.35), 0.2, "red", head = true } },
	},
	["Toucan"] = {
		head = HEAD_BIRD,
		snout = { "big", color = "orange" },
		wings = { "folded", color = "black" },
		belly = { size = 1.5, color = "white", pos = V(0, 0, -0.42) },
		tail = { "feather", color = "black" },
		legs = { "bird", color = "blue" },
		extras = { { "ball", 0.3, V(0, -0.2, -1.45), "red", head = true } },
	},
	["Sloth"] = {
		head = HEAD_QUAD, legs = { "four", thick = 0.34, color = "dark" },
		eyes = { patch = "brown", spread = 0.5 },
		snout = { "muzzle", size = 0.5, color = "cream", nose = "brown" },
		extras = {
			{ "ball", 1.5, V(0, -0.02, -0.28), "cream", head = true },
			{ "rod", V(0.5, -1.25, -0.5), V(0.5, -1.3, -0.95), 0.12, "cream" },
			{ "rod", V(-0.5, -1.25, -0.5), V(-0.5, -1.3, -0.95), 0.12, "cream" },
		},
	},
	["Tiger"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "round", inner = "white", size = 0.8 },
		snout = { "muzzle", color = "white", nose = "pink" },
		stripes = { color = "black", thick = 0.14, at = { 0.1, 0.55 } },
		tail = { "wag", tip = "black" },
		extras = {
			{ "block", V(0.12, 0.1, 0.45), V(0, 0.97, -0.15), "black", head = true },
			{ "block", V(0.12, 0.1, 0.4), V(0.32, 0.92, -0.15), "black", head = true },
			{ "block", V(0.12, 0.1, 0.4), V(-0.32, 0.92, -0.15), "black", head = true },
		},
	},
	["Gorilla"] = {
		body = 2.2, head = { 1.3, 0.95, -0.7 }, legs = { "back", thick = 0.5, color = "main" },
		ears = { "round", size = 0.5, out = 0.95, up = 0.1 },
		snout = { "muzzle", size = 0.85, color = "grey", nose = "black" },
		belly = { size = 1.3, color = "grey", pos = V(0, -0.1, -0.55) },
		extras = {
			{ "rod", V(1.05, 0.4, -0.3), V(1.25, -1.3, -0.7), 0.55, "main" },
			{ "rod", V(-1.05, 0.4, -0.3), V(-1.25, -1.3, -0.7), 0.55, "main" },
			{ "block", V(0.95, 0.16, 0.2), V(0, 0.42, -0.86), "main", head = true },
		},
	},
	["Jade Panther"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "round", inner = "dark", size = 0.75 },
		snout = { "muzzle", size = 0.65, color = "light", nose = "dark" },
		spots = { color = "dark", size = 0.34, dirs = { V(0.6, 0.7, 0.3), V(-0.6, 0.7, 0.4), V(0, 0.8, 0.7) } },
		tail = { "wag", thick = 0.18, tip = "dark" },
		extras = { { "ball", 0.28, V(0, 0.55, -0.82), "green", "Neon", head = true } },
	},
	-- Arctic
	["Penguin"] = {
		head = { 1.3, 1.0, -0.15 },
		snout = { "beak" },
		belly = { size = 1.7, color = "white", pos = V(0, -0.1, -0.3) },
		wings = { "tiny", color = "main" },
		legs = BIRD_FEET,
		extras = { { "ball", 1.0, V(0, -0.1, -0.3), "white", head = true } },
	},
	["Seal"] = {
		head = { 1.3, 0.7, -0.8 },
		snout = { "muzzle", size = 0.75, color = "light" },
		legs = { "flippers" },
		tail = { "flukes" },
		belly = { size = 1.4, color = "light", pos = V(0, -0.35, -0.3) },
		extras = { { "ball", 1.4, V(0, -0.3, 0.65), "main" } },
	},
	["Arctic Fox"] = {
		head = HEAD_QUAD, legs = { "four", color = "silver" },
		ears = { "pointy", color = "silver" },
		snout = { "muzzle", color = "white" },
		tail = { "bushy", tip = "cyan" },
		belly = { color = "white", size = 1.3 },
	},
	["Snowy Owl"] = {
		eyes = { size = 0.5, up = 0.35, patch = "silver" },
		snout = { "hook", color = "black", down = -0.05 },
		wings = { "spread", color = "main", tip = "silver" },
		spots = { color = "grey", size = 0.22, dirs = { V(0.3, -0.3, -1), V(-0.3, -0.3, -1), V(0, -0.6, -1), V(0.5, 0.9, 0.2), V(-0.5, 0.9, 0.2) } },
		tail = { "feather", color = "silver", len = 0.4 },
		legs = { "bird", color = "grey" },
	},
	["Polar Bear"] = {
		body = 2.2, head = { 1.5, 0.85, -0.8 }, legs = { "four", thick = 0.5 },
		ears = { "round", inner = "grey", size = 0.65 },
		snout = { "muzzle", size = 0.75, color = "white" },
		tail = { "short", color = "white" },
	},
	["Walrus"] = {
		body = 2.2, head = { 1.4, 0.75, -0.85 },
		snout = { "muzzle", size = 1.0, color = "tan", nose = "dark" },
		tusks = {},
		legs = { "flippers" },
		tail = { "flukes" },
		extras = { { "ball", 1.5, V(0, -0.35, 0.7), "main" } },
	},
	["Glacier Griffin"] = {
		head = HEAD_QUAD, headColor = "white", legs = FOUR,
		ears = { "tuft", color = "white" },
		snout = { "hook", color = "gold" },
		wings = { "spread", color = "cyan", tip = "white", material = "Ice" },
		tail = { "wag", tip = "white" },
		spikes = { dirs = { V(0, 1, 0.3), V(0, 0.7, 0.8) }, color = "white", material = "Ice", len = 0.45, thick = 0.26 },
	},
	-- Bug Hunter
	["Guard Dog"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "pointy", size = 0.9 },
		snout = { "muzzle", size = 0.8, color = "tan" },
		belly = { color = "tan", size = 1.2 },
		tail = { "wag", thick = 0.16 },
		collar = { color = "red", tag = "silver" },
	},
	["Dragonfly"] = {
		body = 1.4, head = { 1.0, 0.1, -0.85 },
		eyes = { size = 0.6, spread = 0.7, up = 0.25 },
		wings = { "dragonfly" },
		antennae = { tips = false },
		extras = {
			{ "rod", V(0, 0, 0.5), V(0, 0, 1.6), 0.42, "dark" },
			{ "rod", V(0, 0, 1.6), V(0, 0.08, 2.7), 0.28, "main" },
			{ "ball", 0.34, V(0, 0.08, 2.7), "dark" },
		},
	},
	-- Mythic
	["Unicorn"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "horse" },
		snout = { "long", color = "white" },
		horn = { "unicorn", color = "gold", material = "Metal" },
		mane = { colors = { "pink", "purple" } },
		tail = { "horse", colors = { "pink", "purple" } },
	},
	["Griffin"] = {
		head = HEAD_QUAD, headColor = "cream", legs = FOUR,
		ears = { "tuft", color = "cream" },
		snout = { "hook", color = "gold" },
		wings = { "spread", color = "brown", tip = "cream" },
		tail = { "wag", tip = "brown" },
	},
	["Kitsune"] = {
		head = HEAD_QUAD, legs = FOUR,
		ears = { "pointy" },
		snout = { "muzzle", color = "white" },
		tail = { "nine", tip = "yellow", material = "Neon" },
		extras = { { "ball", 0.26, V(0, 0.55, -0.82), "red", "Neon", head = true } },
	},
	["Phoenix"] = {
		head = HEAD_BIRD,
		snout = { "hook", color = "gold" },
		wings = { "spread", color = "orange", tip = "yellow", material = "Neon" },
		belly = { size = 1.4, color = "orange", pos = V(0, -0.35, -0.35) },
		tail = { "fan", material = "Neon" },
		legs = { "bird", color = "gold" },
		extras = {
			{ "rod", V(0, 0.9, 0), V(0, 1.5, 0.4), 0.18, "yellow", "Neon", head = true },
			{ "rod", V(0, 0.85, 0.3), V(0, 1.2, 0.8), 0.14, "orange", "Neon", head = true },
		},
	},
	["Starlight Dragon"] = {
		head = HEAD_QUAD, legs = FOUR,
		snout = { "muzzle", size = 0.85, color = "main", nose = "dark" },
		horn = { "pair", color = "gold", len = 0.55, back = 0.3 },
		wings = { "spread", color = "dark", tip = "purple" },
		belly = { color = "light", size = 1.3 },
		tail = { "dragon", tip = "yellow", material = "Neon" },
		spots = { color = "yellow", material = "Neon", size = 0.22, dirs = { V(0.6, 0.7, 0.3) } },
	},
	-- Swarm Weekend
	["Ladybug Knight"] = {
		head = HEAD_BUG, headColor = "black", legs = { "bug" },
		shell = {},
		spots = { color = "black", size = 0.4, dirs = { V(0.55, 0.75, -0.1), V(-0.55, 0.75, -0.1), V(0.6, 0.55, 0.65), V(-0.6, 0.55, 0.65) } },
		antennae = { tips = false },
		extras = {
			{ "ball", 1.0, V(0, 0.35, 0.3), "silver", "Metal", head = true },
			{ "rod", V(0, 1.0, 0.2), V(0, 1.45, 0.45), 0.16, "red", nil, head = true },
		},
	},
	["Mantis"] = {
		body = 1.5, head = { 0.95, 0.75, -0.7 }, legs = { "bug", count = 4, color = "dark" },
		eyes = { size = 0.6, spread = 0.8, up = 0.2 },
		wings = { "bug", color = "green" },
		antennae = { color = "dark", tips = false },
		extras = {
			{ "rod", V(0, 0, 0.4), V(0, -0.25, 2.0), 0.6, "main" },
			{ "rod", V(0.45, 0, -0.5), V(0.5, 0.35, -1.3), 0.18, "main" },
			{ "rod", V(0.5, 0.35, -1.3), V(0.4, -0.3, -1.6), 0.14, "dark" },
			{ "rod", V(-0.45, 0, -0.5), V(-0.5, 0.35, -1.3), 0.18, "main" },
			{ "rod", V(-0.5, 0.35, -1.3), V(-0.4, -0.3, -1.6), 0.14, "dark" },
		},
	},
	["Beetle Tank"] = {
		head = HEAD_BUG, headColor = "dark", legs = { "bug" },
		shell = { color = "dark" },
		stripes = { color = "silver", material = "Metal", thick = 0.16, at = { -0.35, 0.5 } },
		extras = {
			{ "rod", V(0, 0.4, -0.7), V(0, 1.3, -1.6), 0.22, "silver", "Metal", head = true },
			{ "rod", V(0, 1.3, -1.6), V(0.45, 1.75, -1.75), 0.16, "silver", "Metal", head = true },
			{ "rod", V(0, 1.3, -1.6), V(-0.45, 1.75, -1.75), 0.16, "silver", "Metal", head = true },
		},
	},
	["Bug Queen Jr."] = {
		body = 1.8, head = { 1.2, 0.5, -0.85 }, legs = { "bug", count = 4 },
		wings = { "bug", color = "pink" },
		antennae = { color = "dark", tip = "gold" },
		crown = {},
		tail = { "stinger", color = "gold" },
		extras = {
			{ "ball", 1.5, V(0, -0.15, 0.85), "dark" },
			{ "ball", 1.0, V(0, -0.2, 1.5), "main" },
		},
	},
}

PetModels.Recipes = RECIPES

-- Building --------------------------------------------------------------------

-- Features are applied in this order so part counts and layering are stable.
local FEATURES = {
	{ "neck", neck },
	{ "collar", collar },
	{ "belly", belly },
	{ "stripes", stripes },
	{ "shell", shell },
	{ "spots", spots },
	{ "spikes", spikes },
	{ "legs", legs },
	{ "tail", tail },
	{ "wings", wings },
	{ "ears", ears },
	{ "snout", snout },
	{ "tusks", tusks },
	{ "horn", horn },
	{ "antennae", antennae },
	{ "mane", mane },
	{ "crown", crown },
}

local function makePalette(main)
	return {
		main = main,
		mid = main:Lerp(BLACK, 0.18),
		dark = main:Lerp(BLACK, 0.42),
		light = main:Lerp(WHITE, 0.5),
	}
end

function PetModels.build(petName: string, shiny: boolean): BasePart
	local info = Pets.ByName[petName]
	if info and info.boss then
		-- Boss pets are a pocket-sized copy of their boss.
		local ok, mini = pcall(AttackerModels.build, info.boss, (Bugs.Bosses[info.boss] or {}).kind or "Beetle", { name = petName, color = info.color }, 2)
		if ok and typeof(mini) == "Instance" then
			mini.Name = petName
			mini.Anchored = true
			mini.CanCollide = false
			mini.CanQuery = false
			mini.CanTouch = false
			if shiny then
				local sparkles = Instance.new("Sparkles")
				sparkles.SparkleColor = Color3.fromRGB(255, 240, 160)
				sparkles.Parent = mini
			end
			return mini
		end
	end
	local recipe = RECIPES[petName] or {}
	local main = info and info.color or Color3.fromRGB(200, 200, 210)
	local size = recipe.body or 2

	local root = Instance.new("Part")
	root.Name = petName
	root.Shape = Enum.PartType.Ball
	root.Size = V(size, size, size)
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Material = Enum.Material.SmoothPlastic
	root.CFrame = CFrame.new(0, 0, 0)

	local ctx = {
		root = root,
		shiny = shiny == true,
		palette = makePalette(main),
		count = 1,
		br = size / 2,
		fc = V(0, 0, 0), -- face centre and radius: the head, or the body if there is no head
		fr = size / 2,
		hasHead = false,
	}
	root.Color = col(ctx, "main")
	if ctx.shiny then
		root.Reflectance = 0.12
	end

	local head = recipe.head
	if head then
		ctx.fc = V(0, head[2], head[3])
		ctx.fr = head[1] / 2
		ctx.hasHead = true
		ball(ctx, head[1], ctx.fc, col(ctx, recipe.headColor or "main"))
	end

	for _, feature in FEATURES do
		local options = recipe[feature[1]]
		if options then
			feature[2](ctx, options)
		end
	end
	if recipe.extras then
		extras(ctx, recipe.extras)
	end
	eyes(ctx, recipe.eyes or {})
	-- Where the head is, so hats and glasses can be put on (CosmeticsService).
	root:SetAttribute("HeadCentre", ctx.fc)
	root:SetAttribute("HeadRadius", ctx.fr)

	if ctx.shiny then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 240, 160)
		sparkles.Parent = root
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 230, 150)
		light.Brightness = 1
		light.Range = 7
		light.Parent = root
	end

	return root
end

-- Number of parts in a built pet (root included). Handy for tests.
function PetModels.countParts(root: Instance): number
	local n = 1
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return PetModels
