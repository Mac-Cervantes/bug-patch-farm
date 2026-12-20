-- Builds the look of every attacker (6 themes x 4 archetypes) out of plain
-- parts. No meshes, no textures, no asset ids.
--
--   local root, faceOffset, faceSize = AttackerModels.build(themeName, kind, look, size)
--
-- root       one anchored Part at the origin, not parented, Name = look.name.
--            Everything else is welded to it (WeldConstraint) and follows it.
-- faceOffset where the angry face billboard should sit, for BillboardGui.StudsOffset:
--            X/Y point at the head, Z pushes the face toward the camera so it
--            clears the head instead of being buried inside it.
-- faceSize   (bonus third value) how wide the head is in studs, in case the
--            face should be shrunk to fit it.
--
-- Every model is built facing -Z (the root's LookVector), with +Y up. Ground
-- attackers are made so their feet reach about 1.45 studs below the root's
-- centre, which is where the ground is when the root rides 1.5 studs up.

local AttackerModels = {}

local FLOOR = -1.45
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal
local GLASS = Enum.Material.Glass
local FABRIC = Enum.Material.Fabric
local WOOD = Enum.Material.Wood

local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(25, 25, 30)
local RED = Color3.fromRGB(215, 55, 55)
local ORANGE = Color3.fromRGB(255, 140, 40)
local STICK = Color3.fromRGB(105, 70, 40)

local rad = math.rad
local V3 = Vector3.new

local function shade(color, k)
	return Color3.new(math.clamp(color.R * k, 0, 1), math.clamp(color.G * k, 0, 1), math.clamp(color.B * k, 0, 1))
end

local function newRoot(look, shape, size)
	local root = Instance.new("Part")
	root.Name = (look and look.name) or "Attacker"
	if shape == "Ball" then
		root.Shape = Enum.PartType.Ball
	end
	root.Size = size
	root.Color = (look and look.color) or Color3.fromRGB(160, 160, 160)
	root.Material = SMOOTH
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = CFrame.new()
	return root
end

-- One welded piece. `where` is a Vector3 or a CFrame relative to the root.
local function piece(root, shape, size, where, color, material, transparency)
	local p = Instance.new(shape == "Wedge" and "WedgePart" or "Part")
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	p.Color = color
	p.Material = material or SMOOTH
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 1.5
	local cf = typeof(where) == "CFrame" and where or CFrame.new(where)
	p.CFrame = root.CFrame * cf
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = root
	return p
end

local function ball(root, d, pos, color, material, transparency)
	return piece(root, "Ball", V3(d, d, d), pos, color, material, transparency)
end

-- Upright cylinder (a disc, a post, a hat).
local function cylY(root, d, h, pos, color, material, transparency)
	return piece(root, "Cyl", V3(h, d, d), CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2), color, material, transparency)
end

-- Cylinder lying front to back.
local function cylZ(root, d, len, pos, color, material, transparency)
	return piece(root, "Cyl", V3(len, d, d), CFrame.new(pos) * CFrame.Angles(0, math.pi / 2, 0), color, material, transparency)
end

-- Flat triangular fin or wing sticking out sideways, swept back.
-- side = -1 (left) or 1 (right); tilt (radians) lifts the tip.
local function fin(root, side, span, chord, thick, pos, color, tilt, material, transparency)
	local cf = CFrame.new(pos) * CFrame.Angles(0, 0, -side * (math.pi / 2 - (tilt or 0)))
	return piece(root, "Wedge", V3(thick, span, chord), cf, color, material, transparency)
end

-- Upright triangle seen from the front (ears, tufts); tall edge on the outside.
local function ear(root, side, pos, width, height, thick, color)
	return piece(root, "Wedge", V3(thick, height, width), CFrame.new(pos) * CFrame.Angles(0, side * math.pi / 2, 0), color)
end

-- Thin bar sticking out sideways, its outer end raised by `degrees`.
local function stick(root, side, pos, len, thick, degrees, color, material)
	return piece(root, "Block", V3(len, thick, thick), CFrame.new(pos) * CFrame.Angles(0, 0, side * rad(degrees)), color, material)
end

-- Vertical fin on the spine (shark dorsal, tail fins). Tall edge at the back.
local function spineFin(root, thick, height, length, pos, color, upsideDown)
	local cf = CFrame.new(pos)
	if upsideDown then
		cf = cf * CFrame.Angles(0, 0, math.pi)
	end
	return piece(root, "Wedge", V3(thick, height, length), cf, color)
end

-- How long a leg must be to go from height y down to the ground.
local function reach(y, minimum)
	return math.max(y - FLOOR, minimum)
end

------------------------------------------------------------------------
-- BUGS: big head (root), segmented body behind, six legs, antennae.
------------------------------------------------------------------------

-- Pairs of legs angled out and down from the body.
local function bugLegs(root, s, zs, y0, halfWidth, color, flying)
	local a = rad(40)
	local len = flying and s * 0.45 or math.clamp((y0 - FLOOR) / math.sin(a), s * 0.3, s * 1.2)
	local t = math.max(s * 0.08, 0.12)
	for _, z in zs do
		for _, side in { -1, 1 } do
			local x = side * (halfWidth + math.cos(a) * len / 2)
			local cf = CFrame.new(x, y0 - math.sin(a) * len / 2, z) * CFrame.Angles(0, 0, -side * a)
			piece(root, "Block", V3(len, t, t), cf, color)
		end
	end
end

local function antennae(root, s, len, color)
	for _, side in { -1, 1 } do
		local cf = CFrame.new(side * s * 0.22, s * 0.42 + len * 0.4, -s * 0.22)
			* CFrame.Angles(rad(-30), 0, -side * rad(20))
		piece(root, "Block", V3(s * 0.06, len, s * 0.06), cf, color)
	end
end

local function buildBug(kind, look, s)
	local c = look.color
	local dark = shade(c, 0.55)
	local root = newRoot(look, "Ball", V3(s, s, s))

	if kind == "Beetle" then
		-- Tank: armoured collar, huge domed shell, horn and pincers.
		local plate = Color3.fromRGB(110, 80, 45)
		cylZ(root, s * 1.05, s * 0.3, V3(0, 0, s * 0.4), plate, METAL)
		ball(root, s * 1.25, V3(0, s * 0.08, s * 0.9), c)
		piece(root, "Block", V3(s * 0.05, s * 0.06, s * 1.0), V3(0, s * 0.68, s * 0.9), plate, METAL) -- seam between the wing cases
		piece(root, "Wedge", V3(s * 0.18, s * 0.55, s * 0.35), CFrame.new(0, s * 0.62, -s * 0.22) * CFrame.Angles(0, math.pi, 0), plate) -- horn
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.1, s * 0.1, s * 0.38),
				CFrame.new(side * s * 0.2, -s * 0.28, -s * 0.52) * CFrame.Angles(0, side * rad(20), 0), plate) -- pincers
		end
		bugLegs(root, s, { s * 0.45, s * 0.85, s * 1.25 }, -s * 0.3, s * 0.5, dark, false)
		antennae(root, s, s * 0.35, dark)
	elseif kind == "Locust" then
		-- Fast: long thin body, folded wing covers, big jumping legs.
		cylZ(root, s * 0.6, s * 1.4, V3(0, -s * 0.1, s * 1.0), c)
		ball(root, s * 0.45, V3(0, -s * 0.1, s * 1.75), dark)
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.3, s * 0.06, s * 1.2),
				CFrame.new(side * s * 0.16, s * 0.22, s * 1.15) * CFrame.Angles(0, 0, -side * rad(25)), shade(c, 0.75)) -- wing covers
			-- jumping leg: thigh angled up and back, then a long shin to the ground
			piece(root, "Block", V3(s * 0.12, s * 0.12, s * 0.8),
				CFrame.new(side * s * 0.4, s * 0.1, s * 1.2) * CFrame.Angles(rad(-40), 0, 0), dark)
			local shin = reach(s * 0.36, s * 0.4)
			piece(root, "Block", V3(s * 0.08, shin, s * 0.08), V3(side * s * 0.42, s * 0.36 - shin / 2, s * 1.52), dark)
		end
		bugLegs(root, s, { s * 0.5, s * 0.85 }, -s * 0.25, s * 0.25, dark, false)
		antennae(root, s, s * 0.7, dark)
	elseif kind == "Hornet" then
		-- Flying: striped abdomen, stinger, four see-through wings.
		ball(root, s * 0.7, V3(0, 0, s * 0.62), BLACK)
		ball(root, s * 0.85, V3(0, -s * 0.1, s * 1.2), c)
		cylZ(root, s * 0.87, s * 0.12, V3(0, -s * 0.1, s * 1.2), BLACK)
		cylZ(root, s * 0.75, s * 0.1, V3(0, -s * 0.1, s * 1.42), BLACK)
		piece(root, "Wedge", V3(s * 0.1, s * 0.14, s * 0.4), CFrame.new(0, -s * 0.12, s * 1.75) * CFrame.Angles(0, math.pi, 0), BLACK) -- stinger
		local wing = Color3.fromRGB(215, 235, 255)
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 1.0, s * 0.04, s * 0.45),
				CFrame.new(side * s * 0.65, s * 0.5, s * 0.6) * CFrame.Angles(0, -side * rad(20), side * rad(22)), wing, GLASS, 0.45)
			piece(root, "Block", V3(s * 0.7, s * 0.04, s * 0.32),
				CFrame.new(side * s * 0.5, s * 0.4, s * 0.95) * CFrame.Angles(0, -side * rad(40), side * rad(12)), wing, GLASS, 0.45)
		end
		bugLegs(root, s, { s * 0.45, s * 0.65, s * 0.85 }, -s * 0.28, s * 0.2, BLACK, true)
		antennae(root, s, s * 0.4, BLACK)
	else
		-- Aphid (weak): one plump body, short legs, two little back tubes.
		ball(root, s * 1.1, V3(0, -s * 0.05, s * 0.75), shade(c, 0.9))
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.07, s * 0.25, s * 0.07),
				CFrame.new(side * s * 0.22, s * 0.48, s * 1.05) * CFrame.Angles(rad(30), 0, 0), dark)
		end
		bugLegs(root, s, { s * 0.5, s * 0.8, s * 1.1 }, -s * 0.3, s * 0.4, dark, false)
		antennae(root, s, s * 0.35, dark)
	end
	return root, V3(0, 0, s * 0.62), s
end

------------------------------------------------------------------------
-- ZOMBIES: torso (root, the shirt), head, outstretched arms, legs,
-- patched and torn cartoon clothes. The flying one is a bat.
------------------------------------------------------------------------

local function buildBat(look, s)
	local c = look.color
	local dark = shade(c, 0.55)
	local root = newRoot(look, "Ball", V3(s, s, s))
	ball(root, s * 0.7, V3(0, -s * 0.14, -s * 0.12), c:Lerp(WHITE, 0.35)) -- pale tummy
	for _, side in { -1, 1 } do
		ear(root, side, V3(side * s * 0.28, s * 0.58, 0), s * 0.32, s * 0.45, s * 0.12, dark)
		fin(root, side, s * 0.85, s * 0.75, s * 0.06, V3(side * s * 0.85, s * 0.2, s * 0.05), dark, rad(22))
		fin(root, side, s * 0.65, s * 0.6, s * 0.06, V3(side * s * 1.5, s * 0.22, s * 0.1), dark, rad(-22))
		ball(root, s * 0.14, V3(side * s * 1.22, s * 0.38, -s * 0.2), c) -- wing knuckle
		piece(root, "Block", V3(s * 0.1, s * 0.22, s * 0.1), V3(side * s * 0.18, -s * 0.56, 0), dark) -- feet
	end
	return root, V3(0, 0, s * 0.62), s
end

local function buildZombie(kind, look, s)
	if kind == "Hornet" then
		return buildBat(look, s)
	end
	local skin = look.color
	local w, th, d, head, shirt, pants
	if kind == "Beetle" then
		w, th, d, head = s * 1.0, s * 0.85, s * 0.65, s * 0.6
		shirt, pants = Color3.fromRGB(70, 95, 150), Color3.fromRGB(60, 55, 70)
	elseif kind == "Locust" then
		w, th, d, head = s * 0.6, s * 0.8, s * 0.42, s * 0.6
		shirt, pants = Color3.fromRGB(235, 140, 50), Color3.fromRGB(50, 60, 90)
	else
		w, th, d, head = s * 0.75, s * 0.7, s * 0.5, s * 0.8
		shirt, pants = Color3.fromRGB(190, 80, 75), Color3.fromRGB(80, 100, 150)
	end
	local root = newRoot(look, "Block", V3(w, th, d))
	root.Color = shirt
	local headY = th / 2 + head * 0.45
	piece(root, "Block", V3(head, head * 0.9, head * 0.9), V3(0, headY, 0), skin)

	-- Torn clothes: a hole showing tummy, a sewn-on patch, one sleeve missing,
	-- one trouser leg ripped short.
	piece(root, "Block", V3(w * 0.34, th * 0.3, 0.08), V3(w * 0.22, -th * 0.3, -d / 2), skin)
	piece(root, "Block", V3(w * 0.28, th * 0.24, 0.08), V3(-w * 0.2, th * 0.18, -d / 2), shade(shirt, 1.35), FABRIC)

	local arm = w * 0.26
	local armLen = s * 0.75
	local fast = kind == "Locust"
	for _, side in { -1, 1 } do
		local x = side * (w / 2 + arm / 2)
		-- arms straight out in front (the runner pumps one up, one down)
		local swing = fast and side * rad(35) or (side == 1 and rad(8) or rad(-6))
		piece(root, "Block", V3(arm, arm, armLen),
			CFrame.new(x, th * 0.25, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, 0, -armLen / 2 + d * 0.2), skin)
	end
	piece(root, "Block", V3(arm * 1.2, arm * 1.2, armLen * 0.4), V3(-(w / 2 + arm / 2), th * 0.25, 0), shirt, FABRIC) -- the one sleeve left

	local legLen = reach(-th / 2, s * 0.12)
	local legW = w * 0.38
	local stride = fast and rad(28) or 0
	local hip = V3(0, -th / 2, 0)
	piece(root, "Block", V3(legW, legLen, d * 0.8),
		CFrame.new(hip + V3(-w * 0.26, 0, 0)) * CFrame.Angles(stride, 0, 0) * CFrame.new(0, -legLen / 2, 0), pants, FABRIC)
	local right = CFrame.new(hip + V3(w * 0.26, 0, 0)) * CFrame.Angles(-stride, 0, 0)
	piece(root, "Block", V3(legW, legLen * 0.55, d * 0.8), right * CFrame.new(0, -legLen * 0.275, 0), pants, FABRIC)
	piece(root, "Block", V3(legW * 0.75, legLen * 0.45, d * 0.6), right * CFrame.new(0, -legLen * 0.775, 0), skin)

	if kind == "Beetle" then
		-- Tank: cooking-pot helmet, shoulder pads, big belt.
		cylY(root, head * 1.25, head * 0.5, V3(0, headY + head * 0.42, 0), Color3.fromRGB(150, 155, 165), METAL)
		piece(root, "Block", V3(head * 0.5, head * 0.1, head * 0.12), V3(0, headY + head * 0.5, head * 0.8), Color3.fromRGB(90, 90, 100), METAL) -- pot handle
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(w * 0.4, th * 0.22, d * 1.1), V3(side * w * 0.52, th * 0.48, 0), Color3.fromRGB(120, 125, 135), METAL)
		end
		piece(root, "Block", V3(w * 1.04, th * 0.14, d * 1.04), V3(0, -th * 0.4, 0), Color3.fromRGB(70, 50, 35))
	elseif kind == "Locust" then
		-- Fast: messy hair and a sweatband with a tail flapping behind.
		piece(root, "Block", V3(head * 0.9, head * 0.2, head * 0.85), V3(0, headY + head * 0.5, head * 0.05), Color3.fromRGB(60, 45, 35))
		piece(root, "Block", V3(head * 1.06, head * 0.16, head * 0.96), V3(0, headY + head * 0.2, 0), RED, FABRIC)
		piece(root, "Block", V3(head * 0.14, head * 0.12, head * 0.6),
			CFrame.new(head * 0.2, headY + head * 0.25, head * 0.7) * CFrame.Angles(rad(-15), 0, 0), RED, FABRIC)
	else
		-- Kid: baseball cap.
		local cap = Color3.fromRGB(70, 130, 220)
		piece(root, "Block", V3(head * 1.04, head * 0.28, head * 0.94), V3(0, headY + head * 0.42, 0), cap, FABRIC)
		piece(root, "Block", V3(head * 0.8, head * 0.07, head * 0.45), V3(0, headY + head * 0.32, -head * 0.62), cap, FABRIC)
	end
	return root, V3(0, headY, head * 0.45 + s * 0.15), head
end

------------------------------------------------------------------------
-- SHARKS: round front (root), tapering body, tail, dorsal and side fins,
-- white belly, a row of teeth.
------------------------------------------------------------------------

local function buildShark(kind, look, s)
	local c = look.color
	local dark = shade(c, 0.7)
	local root = newRoot(look, "Ball", V3(s, s, s))
	ball(root, s * 0.9, V3(0, -s * 0.1, s * 0.02), WHITE) -- belly

	local teeth, tailZ
	if kind == "Beetle" then
		-- Hammerhead (tank): thick body and the wide hammer with an eye on each end.
		teeth = 4
		ball(root, s * 0.92, V3(0, -s * 0.02, s * 0.55), c)
		ball(root, s * 0.6, V3(0, 0, s * 1.1), c)
		tailZ = s * 1.5
		piece(root, "Block", V3(s * 1.6, s * 0.28, s * 0.36), V3(0, s * 0.14, -s * 0.36), dark)
		for _, side in { -1, 1 } do
			ball(root, s * 0.2, V3(side * s * 0.8, s * 0.14, -s * 0.42), BLACK)
			fin(root, side, s * 0.55, s * 0.5, s * 0.1, V3(side * s * 0.68, -s * 0.22, s * 0.25), dark, rad(-20))
		end
		spineFin(root, s * 0.14, s * 0.6, s * 0.65, V3(0, s * 0.68, s * 0.3), dark)
	elseif kind == "Locust" then
		-- Speedy (fast): long and thin, swept fins, racing stripes.
		teeth = 3
		ball(root, s * 0.72, V3(0, 0, s * 0.55), c)
		ball(root, s * 0.48, V3(0, 0, s * 1.05), c)
		ball(root, s * 0.3, V3(0, 0, s * 1.42), c)
		tailZ = s * 1.7
		for _, side in { -1, 1 } do
			fin(root, side, s * 0.6, s * 0.7, s * 0.06, V3(side * s * 0.7, -s * 0.18, s * 0.35), dark, rad(-10))
			piece(root, "Block", V3(s * 0.05, s * 0.09, s * 0.8), V3(side * s * 0.44, s * 0.12, s * 0.3), Color3.fromRGB(255, 235, 90), NEON)
		end
		spineFin(root, s * 0.1, s * 0.5, s * 0.9, V3(0, s * 0.6, s * 0.35), dark)
	elseif kind == "Hornet" then
		-- Flying: big wings and a propeller on its back.
		teeth = 3
		ball(root, s * 0.78, V3(0, 0, s * 0.52), c)
		ball(root, s * 0.5, V3(0, 0, s * 0.98), c)
		tailZ = s * 1.32
		for _, side in { -1, 1 } do
			fin(root, side, s * 1.1, s * 0.75, s * 0.07, V3(side * s * 0.95, s * 0.12, s * 0.2), dark, rad(20))
		end
		cylY(root, s * 0.1, s * 0.34, V3(0, s * 0.62, s * 0.05), BLACK)
		piece(root, "Block", V3(s * 1.0, s * 0.05, s * 0.16), V3(0, s * 0.8, s * 0.05), RED)
		piece(root, "Block", V3(s * 0.16, s * 0.05, s * 1.0), V3(0, s * 0.81, s * 0.05), RED)
	else
		-- Baby (weak): stubby, small fins, two teeth.
		teeth = 2
		ball(root, s * 0.65, V3(0, 0, s * 0.5), c)
		tailZ = s * 0.92
		for _, side in { -1, 1 } do
			fin(root, side, s * 0.35, s * 0.35, s * 0.08, V3(side * s * 0.6, -s * 0.2, s * 0.1), dark, rad(-20))
		end
		spineFin(root, s * 0.12, s * 0.4, s * 0.45, V3(0, s * 0.62, s * 0.12), dark)
	end

	-- Tail fin: tall top blade, shorter bottom blade.
	spineFin(root, s * 0.1, s * 0.6, s * 0.45, V3(0, s * 0.28, tailZ), dark)
	spineFin(root, s * 0.1, s * 0.4, s * 0.36, V3(0, -s * 0.2, tailZ - s * 0.04), dark, true)

	-- Mouth with a row of square cartoon teeth.
	piece(root, "Block", V3(s * 0.62, s * 0.17, s * 0.12), V3(0, -s * 0.25, -s * 0.4), Color3.fromRGB(70, 35, 50))
	local gap = s * 0.15
	for i = 1, teeth do
		local x = (i - (teeth + 1) / 2) * gap
		piece(root, "Block", V3(s * 0.11, s * 0.1, s * 0.05), V3(x, -s * 0.21, -s * 0.47), WHITE)
	end
	return root, V3(0, s * 0.05, s * 0.7), s
end

------------------------------------------------------------------------
-- LIONS: big head (root) with mane, snout and ears, body on four legs,
-- tail with a tuft. Cheetah has spots, the flying one has wings.
------------------------------------------------------------------------

local function buildLion(kind, look, s)
	local c = look.color
	local cream = c:Lerp(WHITE, 0.55)
	local root = newRoot(look, "Ball", V3(s, s, s))
	local flying = kind == "Hornet"

	-- face bits shared by all four
	for _, side in { -1, 1 } do
		ball(root, s * 0.3, V3(side * s * 0.36, s * 0.42, -s * 0.04), shade(c, 0.85)) -- ears
	end
	ball(root, s * 0.42, V3(0, -s * 0.14, -s * 0.38), cream) -- snout
	piece(root, "Block", V3(s * 0.14, s * 0.09, s * 0.08), V3(0, -s * 0.05, -s * 0.6), Color3.fromRGB(70, 40, 35)) -- nose

	local bodyY, bodyR, frontZ, backZ, tailZ
	local legD = s * 0.22
	local tailLen = s * 0.7
	local tuft = shade(c, 0.5)
	if kind == "Beetle" then
		-- Big Lion (tank): double mane, barrel chest, crown.
		local mane = Color3.fromRGB(125, 68, 28)
		cylZ(root, s * 1.35, s * 0.4, V3(0, s * 0.12, s * 0.12), mane)
		cylZ(root, s * 1.5, s * 0.26, V3(0, s * 0.19, s * 0.36), shade(mane, 0.75))
		cylY(root, s * 0.42, s * 0.2, V3(0, s * 0.58, -s * 0.05), Color3.fromRGB(255, 205, 60), NEON)
		ball(root, s * 0.98, V3(0, -s * 0.18, s * 0.7), c)
		ball(root, s * 0.88, V3(0, -s * 0.2, s * 1.25), c)
		bodyY, bodyR, frontZ, backZ, tailZ = -s * 0.2, s * 0.4, s * 0.6, s * 1.35, s * 1.65
		legD = s * 0.3
		tuft = mane
	elseif kind == "Locust" then
		-- Cheetah (fast): no mane, long thin body, long legs, spots.
		cylZ(root, s * 0.5, s * 1.3, V3(0, -s * 0.15, s * 0.95), c)
		ball(root, s * 0.52, V3(0, -s * 0.15, s * 1.6), c)
		bodyY, bodyR, frontZ, backZ, tailZ = -s * 0.15, s * 0.22, s * 0.55, s * 1.55, s * 1.82
		legD = s * 0.15
		tailLen = s * 0.95
		tuft = BLACK
		local spot = Color3.fromRGB(70, 50, 30)
		ball(root, s * 0.16, V3(s * 0.19, s * 0.03, s * 0.6), spot)
		ball(root, s * 0.16, V3(-s * 0.19, s * 0.03, s * 0.9), spot)
		ball(root, s * 0.16, V3(s * 0.19, s * 0.03, s * 1.2), spot)
		ball(root, s * 0.14, V3(-s * 0.2, s * 0.44, s * 0.08), spot)
		ball(root, s * 0.14, V3(s * 0.2, s * 0.44, s * 0.08), spot)
	elseif flying then
		-- Winged Lion: golden mane and two-part feathered wings.
		cylZ(root, s * 1.35, s * 0.38, V3(0, 0, s * 0.12), Color3.fromRGB(255, 200, 70))
		ball(root, s * 0.8, V3(0, -s * 0.2, s * 0.65), c)
		ball(root, s * 0.72, V3(0, -s * 0.2, s * 1.15), c)
		bodyY, bodyR, frontZ, backZ, tailZ = -s * 0.2, s * 0.32, s * 0.55, s * 1.2, s * 1.45
		tuft = Color3.fromRGB(255, 200, 70)
		for _, side in { -1, 1 } do
			fin(root, side, s * 1.0, s * 0.75, s * 0.08, V3(side * s * 0.8, s * 0.35, s * 0.85), WHITE, rad(30))
			fin(root, side, s * 0.7, s * 0.55, s * 0.07, V3(side * s * 1.5, s * 0.55, s * 0.95), Color3.fromRGB(225, 235, 255), rad(5))
		end
	else
		-- Lion Cub (weak): small round body, a little tuft of hair, no mane.
		ball(root, s * 0.25, V3(0, s * 0.5, -s * 0.05), shade(c, 0.7))
		ball(root, s * 0.8, V3(0, -s * 0.2, s * 0.7), c)
		bodyY, bodyR, frontZ, backZ, tailZ = -s * 0.2, s * 0.32, s * 0.5, s * 0.9, s * 1.05
		tailLen = s * 0.5
	end

	local top = bodyY - bodyR * 0.5
	local legLen = flying and s * 0.4 or reach(top, s * 0.25)
	for _, z in { frontZ, backZ } do
		for _, side in { -1, 1 } do
			cylY(root, legD, legLen, V3(side * bodyR * 0.75, top - legLen / 2, z), shade(c, 0.9))
		end
	end

	-- tail angled up behind, with a tuft on the end
	local a = rad(40)
	local base = V3(0, bodyY, tailZ)
	local dir = V3(0, math.sin(a), math.cos(a))
	piece(root, "Block", V3(s * 0.08, s * 0.08, tailLen), CFrame.new(base + dir * (tailLen / 2)) * CFrame.Angles(-a, 0, 0), c)
	ball(root, s * 0.22, base + dir * tailLen, tuft)

	return root, V3(0, s * 0.05, s * 0.72), s
end

------------------------------------------------------------------------
-- UFOS: engine pod (root) under a saucer disc, glowing glass dome with a
-- little alien inside, neon rim lights.
------------------------------------------------------------------------

local LIGHTS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 230, 80),
	Color3.fromRGB(90, 255, 140),
	Color3.fromRGB(90, 200, 255),
}

local function rimLights(root, count, radius, y, d)
	for i = 1, count do
		local a = (i - 0.5) / count * math.pi * 2
		ball(root, d, V3(math.cos(a) * radius, y, math.sin(a) * radius), LIGHTS[(i - 1) % #LIGHTS + 1], NEON)
	end
end

local function buildUfo(kind, look, s)
	local c = look.color
	local hull = c:Lerp(WHITE, 0.25)
	local root = newRoot(look, "Ball", V3(s, s, s))
	local discY = s * 0.18
	local domeY = s * 0.45
	local glow = Color3.fromRGB(140, 255, 220)

	if kind == "Beetle" then
		-- Mothership (tank): two decks, armour ring, cannons, tractor beam.
		domeY = s * 0.62
		cylY(root, s * 2.0, s * 0.28, V3(0, discY, 0), hull, METAL)
		cylY(root, s * 1.25, s * 0.22, V3(0, discY + s * 0.24, 0), shade(c, 0.8), METAL)
		cylY(root, s * 1.35, s * 0.2, V3(0, -s * 0.06, 0), shade(c, 0.6), METAL)
		cylY(root, s * 0.45, s * 0.1, V3(0, -s * 0.5, 0), glow, NEON)
		for _, side in { -1, 1 } do
			cylZ(root, s * 0.16, s * 0.55, V3(side * s * 0.6, discY - s * 0.12, -s * 0.85), Color3.fromRGB(60, 62, 75), METAL)
		end
		rimLights(root, 8, s * 0.97, discY, s * 0.16)
	elseif kind == "Locust" then
		-- Scout (fast): thin disc with a glowing rim, tail fin, rear thrusters.
		cylY(root, s * 1.6, s * 0.14, V3(0, discY, 0), hull, METAL)
		cylY(root, s * 1.64, s * 0.05, V3(0, discY, 0), glow, NEON)
		spineFin(root, s * 0.08, s * 0.45, s * 0.55, V3(0, discY + s * 0.28, s * 0.55), shade(c, 0.7))
		for _, side in { -1, 1 } do
			ball(root, s * 0.22, V3(side * s * 0.3, discY, s * 0.8), ORANGE, NEON)
		end
		rimLights(root, 3, s * 0.78, discY + s * 0.04, s * 0.14)
	elseif kind == "Hornet" then
		-- Alien Jet (flying): swept wings, twin jet engines with flames, tail fin.
		cylY(root, s * 1.25, s * 0.18, V3(0, discY, 0), hull, METAL)
		for _, side in { -1, 1 } do
			fin(root, side, s * 0.95, s * 0.8, s * 0.08, V3(side * s * 1.05, discY, s * 0.2), shade(c, 0.8), rad(8))
			cylZ(root, s * 0.3, s * 0.65, V3(side * s * 0.36, s * 0.02, s * 0.7), Color3.fromRGB(80, 82, 95), METAL)
			ball(root, s * 0.28, V3(side * s * 0.36, s * 0.02, s * 1.08), ORANGE, NEON)
			ball(root, s * 0.14, V3(side * s * 1.45, discY + s * 0.08, s * 0.5), LIGHTS[side == 1 and 3 or 1], NEON)
		end
		spineFin(root, s * 0.08, s * 0.45, s * 0.5, V3(0, discY + s * 0.3, s * 0.55), shade(c, 0.7))
	else
		-- Mini Saucer (weak): one small disc, four lights, a wobbly antenna.
		cylY(root, s * 1.5, s * 0.2, V3(0, discY, 0), hull, METAL)
		cylY(root, s * 0.05, s * 0.3, V3(0, domeY + s * 0.55, 0), Color3.fromRGB(90, 92, 105), METAL)
		ball(root, s * 0.14, V3(0, domeY + s * 0.74, 0), RED, NEON)
		rimLights(root, 4, s * 0.72, discY, s * 0.16)
	end

	-- little green alien under the glass
	local alienY = domeY + s * 0.2
	local green = Color3.fromRGB(125, 225, 95)
	ball(root, s * 0.42, V3(0, alienY, 0), green)
	ball(root, s * 0.9, V3(0, domeY, 0), glow, GLASS, 0.55)
	return root, V3(0, alienY, s * 0.52), s * 0.6
end

------------------------------------------------------------------------
-- SNOWMEN: stacked snowballs, stick arms, carrot nose, hats and scarves.
------------------------------------------------------------------------

local function carrot(root, s, y, z, len)
	cylZ(root, s * 0.13, len, V3(0, y, -(z + len / 2 - s * 0.03)), ORANGE)
end

local function stickArms(root, s, halfWidth, y, len, degrees)
	for _, side in { -1, 1 } do
		local a = rad(degrees)
		stick(root, side, V3(side * (halfWidth + math.cos(a) * len / 2 - s * 0.04), y + math.sin(a) * len / 2, 0),
			len, math.max(s * 0.06, 0.1), degrees, STICK, WOOD)
	end
end

local function buildSnowman(kind, look, s)
	local c = look.color
	local root = newRoot(look, "Ball", V3(s, s, s))

	if kind == "Beetle" then
		-- Giant Snowman (tank): three snowballs, top hat, scarf, coal buttons.
		local headY, headD = s * 1.22, s * 0.58
		ball(root, s * 0.78, V3(0, s * 0.68, 0), c)
		ball(root, headD, V3(0, headY, 0), c)
		cylY(root, s * 0.72, s * 0.06, V3(0, headY + s * 0.25, 0), BLACK)
		cylY(root, s * 0.46, s * 0.42, V3(0, headY + s * 0.48, 0), BLACK)
		cylY(root, s * 0.48, s * 0.1, V3(0, headY + s * 0.33, 0), RED, FABRIC)
		cylY(root, s * 0.62, s * 0.14, V3(0, s * 0.99, 0), RED, FABRIC)
		piece(root, "Block", V3(s * 0.16, s * 0.42, s * 0.06), V3(s * 0.18, s * 0.8, -s * 0.37), RED, FABRIC)
		stickArms(root, s, s * 0.39, s * 0.72, s * 0.75, 25)
		for _, side in { -1, 1 } do -- twig fingers
			stick(root, side, V3(side * s * 1.0, s * 1.08, 0), s * 0.25, math.max(s * 0.05, 0.1), 70, STICK, WOOD)
		end
		carrot(root, s, headY, headD / 2, s * 0.32)
		ball(root, s * 0.1, V3(0, s * 0.62, -s * 0.38), BLACK)
		ball(root, s * 0.1, V3(-s * 0.02, s * 0.4, -s * 0.3), BLACK)
		ball(root, s * 0.1, V3(0, s * 0.15, -s * 0.48), BLACK)
		return root, V3(0, headY, s * 0.5), headD
	elseif kind == "Locust" then
		-- Sled Snowman (fast): rides a wooden sled, bobble hat, scarf streaming behind.
		local headY, headD = s * 0.7, s * 0.64
		local wood = Color3.fromRGB(160, 105, 60)
		local blue = Color3.fromRGB(60, 120, 220)
		piece(root, "Block", V3(s * 0.95, s * 0.08, s * 1.7), V3(0, -s * 0.5, s * 0.1), wood, WOOD)
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.08, s * 0.14, s * 1.85), V3(side * s * 0.4, -s * 0.61, s * 0.1), Color3.fromRGB(170, 175, 185), METAL)
		end
		piece(root, "Block", V3(s * 0.95, s * 0.2, s * 0.08),
			CFrame.new(0, -s * 0.45, -s * 0.78) * CFrame.Angles(rad(-25), 0, 0), wood, WOOD) -- curled front
		ball(root, headD, V3(0, headY, 0), c)
		cylY(root, s * 0.52, s * 0.24, V3(0, headY + s * 0.3, 0), blue, FABRIC)
		ball(root, s * 0.18, V3(0, headY + s * 0.5, 0), WHITE)
		cylY(root, s * 0.55, s * 0.12, V3(0, s * 0.43, 0), RED, FABRIC)
		piece(root, "Block", V3(s * 0.14, s * 0.05, s * 0.7),
			CFrame.new(s * 0.1, s * 0.52, s * 0.6) * CFrame.Angles(rad(-15), 0, 0), RED, FABRIC)
		stickArms(root, s, s * 0.45, s * 0.1, s * 0.55, -15)
		carrot(root, s, headY, headD / 2, s * 0.3)
		return root, V3(0, headY, s * 0.52), headD
	elseif kind == "Hornet" then
		-- Snow Owl Bandit (flying): round owl, wings, ear tufts, mask, loot sack.
		local headY, headD = s * 0.6, s * 0.78
		local grey = Color3.fromRGB(190, 205, 225)
		ball(root, headD, V3(0, headY, -s * 0.04), c)
		piece(root, "Block", V3(s * 0.72, s * 0.18, s * 0.1), V3(0, headY + s * 0.08, -s * 0.38), BLACK, FABRIC) -- bandit mask
		piece(root, "Block", V3(s * 0.13, s * 0.13, s * 0.14),
			CFrame.new(0, headY - s * 0.08, -s * 0.44) * CFrame.Angles(0, 0, rad(45)), ORANGE) -- beak
		for _, side in { -1, 1 } do
			ear(root, side, V3(side * s * 0.24, headY + s * 0.42, -s * 0.04), s * 0.22, s * 0.26, s * 0.1, grey)
			fin(root, side, s * 0.95, s * 0.7, s * 0.08, V3(side * s * 0.9, s * 0.15, s * 0.05), grey, rad(18))
			piece(root, "Block", V3(s * 0.14, s * 0.1, s * 0.22), V3(side * s * 0.2, -s * 0.52, -s * 0.08), ORANGE) -- feet
		end
		piece(root, "Block", V3(s * 0.42, s * 0.06, s * 0.4),
			CFrame.new(0, -s * 0.22, s * 0.6) * CFrame.Angles(rad(20), 0, 0), grey) -- tail feathers
		ball(root, s * 0.42, V3(s * 0.3, -s * 0.5, s * 0.25), Color3.fromRGB(150, 110, 70), FABRIC) -- loot sack
		return root, V3(0, headY, s * 0.55), headD
	end

	-- Snowball (weak): one snowball with stick arms, carrot nose and a tiny beanie.
	cylY(root, s * 0.52, s * 0.2, V3(0, s * 0.46, 0), RED, FABRIC)
	ball(root, s * 0.18, V3(0, s * 0.62, 0), WHITE)
	stickArms(root, s, s * 0.5, s * 0.05, s * 0.5, 25)
	carrot(root, s, 0, s * 0.5, s * 0.3)
	return root, V3(0, 0, s * 0.68), s
end

------------------------------------------------------------------------
-- DINOS: big head (root) with a toothy snout, body and tail behind.
-- Aphid = Mini Dino, Locust = Raptor, Beetle = Triceratops,
-- Hornet = Pterodactyl, Boss = T-Rex (boss fights and the Baby T-Rex pet).
------------------------------------------------------------------------

local function dinoTail(root, s, base, len, thick, color, degrees)
	local a = rad(degrees or 15)
	local dir = V3(0, math.sin(a), math.cos(a))
	piece(root, "Block", V3(thick, thick, len * 0.6), CFrame.new(base + dir * (len * 0.3)) * CFrame.Angles(-a, 0, 0), color)
	piece(root, "Block", V3(thick * 0.6, thick * 0.6, len * 0.5), CFrame.new(base + dir * (len * 0.8)) * CFrame.Angles(-a, 0, 0), color)
end

local function buildDino(kind, look, s)
	local c = look.color
	local belly = c:Lerp(WHITE, 0.55)
	local dark = shade(c, 0.65)
	local root = newRoot(look, "Ball", V3(s, s, s))
	local flying = kind == "Hornet"

	if flying then
		-- Pterodactyl: long beak, head crest, wide leathery wings.
		piece(root, "Block", V3(s * 0.22, s * 0.2, s * 0.9), V3(0, -s * 0.1, -s * 0.75), ORANGE)
		spineFin(root, s * 0.1, s * 0.5, s * 0.8, V3(0, s * 0.45, s * 0.35), dark)
		ball(root, s * 0.75, V3(0, -s * 0.2, s * 0.7), c)
		ball(root, s * 0.5, V3(0, -s * 0.25, s * 1.15), c)
		for _, side in { -1, 1 } do
			fin(root, side, s * 1.3, s * 0.9, s * 0.07, V3(side * s * 0.95, -s * 0.05, s * 0.75), dark, rad(15))
			fin(root, side, s * 0.9, s * 0.6, s * 0.06, V3(side * s * 1.95, s * 0.2, s * 0.9), belly, rad(0))
			cylY(root, s * 0.1, s * 0.35, V3(side * s * 0.15, -s * 0.7, s * 0.9), ORANGE)
		end
		return root, V3(0, s * 0.05, s * 0.7), s
	end

	-- snout and teeth, shared by everything that walks
	local jaw = kind == "Boss" and 1.25 or 1
	piece(root, "Block", V3(s * 0.62 * jaw, s * 0.36, s * 0.6 * jaw), V3(0, -s * 0.08, -s * 0.5 * jaw), c)
	piece(root, "Block", V3(s * 0.56 * jaw, s * 0.1, s * 0.56 * jaw), V3(0, -s * 0.3, -s * 0.5 * jaw), WHITE)
	piece(root, "Block", V3(s * 0.54 * jaw, s * 0.14, s * 0.5 * jaw), V3(0, -s * 0.42, -s * 0.44 * jaw), dark)

	local bodyY, bodyR, legZs, legD, tailBase, tailLen, tailThick
	if kind == "Beetle" then
		-- Triceratops (tank): bony frill, three horns, four tree-trunk legs.
		cylZ(root, s * 1.7, s * 0.18, V3(0, s * 0.3, s * 0.42), dark)
		cylZ(root, s * 1.35, s * 0.2, V3(0, s * 0.3, s * 0.38), belly)
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.12, s * 0.12, s * 0.7), CFrame.new(side * s * 0.25, s * 0.5, -s * 0.5) * CFrame.Angles(rad(25), 0, 0), WHITE)
		end
		piece(root, "Block", V3(s * 0.14, s * 0.4, s * 0.14), CFrame.new(0, s * 0.25, -s * 0.85) * CFrame.Angles(rad(-20), 0, 0), WHITE)
		ball(root, s * 1.25, V3(0, -s * 0.15, s * 1.05), c)
		ball(root, s * 1.1, V3(0, -s * 0.2, s * 1.75), c)
		bodyY, bodyR, legZs, legD = -s * 0.2, s * 0.5, { s * 0.9, s * 1.85 }, s * 0.36
		tailBase, tailLen, tailThick = V3(0, -s * 0.2, s * 2.2), s * 0.9, s * 0.3
	elseif kind == "Boss" then
		-- T-Rex: giant jaws, upright body, two huge legs, tiny arms, back spikes.
		ball(root, s * 1.3, V3(0, -s * 0.55, s * 0.85), c)
		ball(root, s * 1.15, V3(0, -s * 0.8, s * 1.6), c)
		ball(root, s * 0.9, V3(0, -s * 0.6, s * 0.75), belly)
		for i = 0, 4 do
			spineFin(root, s * 0.1, s * 0.35, s * 0.4, V3(0, s * 0.2 - i * s * 0.14, s * 0.55 + i * s * 0.42), dark)
		end
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.12, s * 0.12, s * 0.4), CFrame.new(side * s * 0.55, -s * 0.55, s * 0.3) * CFrame.Angles(rad(-30), 0, 0), c)
			ball(root, s * 0.18, V3(side * s * 0.3, s * 0.42, -s * 0.2), dark) -- angry brow ridges
		end
		bodyY, bodyR, legZs, legD = -s * 0.8, s * 0.55, { s * 1.45 }, s * 0.5
		tailBase, tailLen, tailThick = V3(0, -s * 0.8, s * 2.05), s * 1.8, s * 0.5
	elseif kind == "Locust" then
		-- Raptor (fast): lean body, long stiff tail, stripes, head feathers.
		cylZ(root, s * 0.6, s * 1.1, V3(0, -s * 0.2, s * 0.9), c)
		for i = 0, 2 do
			piece(root, "Block", V3(s * 0.62, s * 0.5, s * 0.1), V3(0, -s * 0.12, s * 0.6 + i * s * 0.3), dark)
		end
		for _, side in { -1, 0, 1 } do
			piece(root, "Block", V3(s * 0.08, s * 0.4, s * 0.08), CFrame.new(side * s * 0.14, s * 0.6, s * 0.1) * CFrame.Angles(rad(25), 0, 0), RED)
		end
		for _, side in { -1, 1 } do
			piece(root, "Block", V3(s * 0.08, s * 0.08, s * 0.35), V3(side * s * 0.34, -s * 0.3, s * 0.4), c)
		end
		bodyY, bodyR, legZs, legD = -s * 0.2, s * 0.3, { s * 1.15 }, s * 0.18
		tailBase, tailLen, tailThick = V3(0, -s * 0.2, s * 1.4), s * 1.5, s * 0.22
	else
		-- Mini Dino (weak): little round body, stubby tail, belly patch.
		ball(root, s * 0.85, V3(0, -s * 0.25, s * 0.7), c)
		ball(root, s * 0.6, V3(0, -s * 0.32, s * 0.6), belly)
		for i = 0, 2 do
			ball(root, s * 0.16, V3(0, s * 0.42 - i * s * 0.12, s * 0.25 + i * s * 0.3), dark)
		end
		bodyY, bodyR, legZs, legD = -s * 0.25, s * 0.35, { s * 0.8 }, s * 0.2
		tailBase, tailLen, tailThick = V3(0, -s * 0.25, s * 1.05), s * 0.6, s * 0.2
	end

	local top = bodyY - bodyR * 0.5
	local legLen = reach(top, s * 0.3)
	for _, z in legZs do
		for _, side in { -1, 1 } do
			cylY(root, legD, legLen, V3(side * bodyR * 0.8, top - legLen / 2, z), dark)
			piece(root, "Block", V3(legD * 1.1, legD * 0.4, legD * 1.6), V3(side * bodyR * 0.8, top - legLen + legD * 0.2, z - legD * 0.4), dark)
		end
	end
	dinoTail(root, s, tailBase, tailLen, tailThick, c, kind == "Boss" and 8 or 15)

	return root, V3(0, s * 0.12, s * 0.72), s
end

------------------------------------------------------------------------

local BUILDERS = {
	Dinos = buildDino,
	Bugs = buildBug,
	Zombies = buildZombie,
	Sharks = buildShark,
	Lions = buildLion,
	UFOs = buildUfo,
	Snowmen = buildSnowman,
}

local function plainBall(look, size)
	return newRoot(look, "Ball", V3(size, size, size)), V3(0, 0, 0), size
end

-- Returns: root part, face billboard offset (StudsOffset), head width in studs.
function AttackerModels.build(themeName, kind, look, size)
	size = tonumber(size) or 2
	if type(look) ~= "table" or typeof(look.color) ~= "Color3" then
		look = { name = type(look) == "table" and look.name or tostring(kind), color = Color3.fromRGB(160, 160, 160) }
	end
	local builder = BUILDERS[themeName]
	if not builder then
		return plainBall(look, size)
	end
	-- A mistake in one model must never stop a wave from spawning.
	local ok, root, offset, faceSize = pcall(builder, kind, look, size)
	if not ok or not root then
		warn("AttackerModels: could not build " .. tostring(themeName) .. "/" .. tostring(kind) .. ": " .. tostring(root))
		return plainBall(look, size)
	end
	root.Name = look.name or tostring(kind)
	return root, offset, faceSize
end

return AttackerModels
