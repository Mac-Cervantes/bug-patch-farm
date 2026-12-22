-- Garden furniture and decor (see shared/Decor.lua). Looks only. Only the
-- owner can buy, show or put away the pieces in their garden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Decor = require(ReplicatedStorage.Shared.Decor)

local DecorService = {}

local DataService, onChanged, notify, PlotService, BugService
local yards = {} -- [Player] = Model
local standing = {} -- [Player] = { [piece] = Vector3 } pieces that can still be smashed

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Y = Decor.Yard
local CELLS = Y.Columns * Y.Rows

-- data.yard is the list of pieces standing in the backyard:
--   { name, cell (1..CELLS), broken }
-- data.decorStored[name] counts pieces put into storage.
local function ensure(data)
	data.yard = data.yard or {}
	data.decorStored = data.decorStored or {}
	-- Saves from before the backyard kept one flag per piece.
	if data.decor then
		for _, item in Decor.List do
			local value = data.decor[item.name]
			if value == true or value == "broken" then
				table.insert(data.yard, { name = item.name, cell = #data.yard + 1, broken = value == "broken" })
			elseif value == false then
				data.decorStored[item.name] = (data.decorStored[item.name] or 0) + 1
			end
		end
		data.decor = nil
	end
end

local function freeCell(data)
	local used = {}
	for _, piece in data.yard do
		used[piece.cell] = true
	end
	for cell = 1, CELLS do
		if not used[cell] then
			return cell
		end
	end
	return nil
end

local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder upright

-- Every piece is built around `at`, a CFrame on the ground.
local function builder(model, at)
	return function(shape, size, offset, color, material, solid)
		local p = Instance.new(shape == "Seat" and "Seat" or "Part")
		if shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		elseif shape == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
		end
		p.Anchored = true
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.CanCollide = solid == true or shape == "Seat"
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = at * (typeof(offset) == "CFrame" and offset or CFrame.new(offset))
		p.Parent = model
		return p
	end
end

local WOOD = rgb(150, 100, 55)
local STONE = rgb(200, 200, 208)

-- Every piece must fit inside one backyard spot (Decor.Yard.Cell, 6.5 studs),
-- or it pokes into the piece beside it.
local BUILD = {}

BUILD["Pink Flamingo"] = function(add)
	local pink = rgb(255, 120, 170)
	add("Block", Vector3.new(0.15, 2.4, 0.15), Vector3.new(0, 1.2, 0), rgb(240, 200, 90))
	add("Ball", Vector3.new(1.3, 1.1, 1.8), Vector3.new(0, 2.8, 0), pink)
	add("Block", Vector3.new(0.3, 1.5, 0.3), CFrame.new(0, 3.7, -0.8) * CFrame.Angles(math.rad(-20), 0, 0), pink)
	add("Ball", Vector3.new(0.6, 0.6, 0.6), Vector3.new(0, 4.5, -1.1), pink)
	add("Block", Vector3.new(0.2, 0.2, 0.6), Vector3.new(0, 4.4, -1.5), rgb(30, 30, 30))
end

BUILD["Firefly Lantern"] = function(add)
	add("Block", Vector3.new(0.3, 3.4, 0.3), Vector3.new(0, 1.7, 0), WOOD, Enum.Material.Wood)
	add("Block", Vector3.new(1.6, 0.25, 0.3), Vector3.new(0.6, 3.5, 0), WOOD, Enum.Material.Wood)
	add("Block", Vector3.new(0.08, 0.6, 0.08), Vector3.new(1.2, 3.1, 0), rgb(60, 60, 65), Enum.Material.Metal)
	add("Cyl", Vector3.new(0.2, 1.0, 1.0), CFrame.new(1.2, 2.8, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(190, 150, 60), Enum.Material.Metal) -- lid
	local jar = add("Cyl", Vector3.new(1.3, 1.1, 1.1), CFrame.new(1.2, 2.1, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(200, 235, 255), Enum.Material.Glass)
	jar.Transparency = 0.6
	for i, offset in { Vector3.new(0.15, 0.2, 0.1), Vector3.new(-0.2, -0.1, -0.15), Vector3.new(0.05, -0.3, 0.2), Vector3.new(-0.1, 0.35, -0.05), Vector3.new(0.2, -0.05, -0.2) } do
		local fly = add("Ball", Vector3.new(0.22, 0.22, 0.22), Vector3.new(1.2, 2.1, 0) + offset, rgb(210, 255, 110), Enum.Material.Neon)
		if i == 1 then
			local light = Instance.new("PointLight")
			light.Color = rgb(210, 255, 110)
			light.Range = 14
			light.Brightness = 1.4
			light.Parent = fly
		end
	end
end

BUILD["Bench"] = function(add)
	add("Seat", Vector3.new(5, 0.4, 1.6), Vector3.new(0, 1.5, 0), WOOD, Enum.Material.Wood)
	add("Block", Vector3.new(5, 1.6, 0.3), Vector3.new(0, 2.5, 0.8), WOOD, Enum.Material.Wood, true)
	for _, x in { -2.2, 2.2 } do
		add("Block", Vector3.new(0.4, 1.4, 1.6), Vector3.new(x, 0.7, 0), rgb(60, 60, 65), Enum.Material.Metal, true)
	end
end

BUILD["Lamp Post"] = function(add)
	add("Cyl", Vector3.new(8, 0.4, 0.4), CFrame.new(0, 4, 0) * UP, rgb(40, 40, 45), Enum.Material.Metal, true)
	add("Cyl", Vector3.new(0.5, 1.4, 1.4), CFrame.new(0, 0.45, 0) * UP, rgb(40, 40, 45), Enum.Material.Metal) -- top stands proud of the lawn
	local bulb = add("Ball", Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 8.5, 0), rgb(255, 235, 160), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 230, 160)
	light.Range = 22
	light.Brightness = 1.5
	light.Parent = bulb
end

BUILD["Birdbath"] = function(add)
	add("Cyl", Vector3.new(2.6, 0.8, 0.8), CFrame.new(0, 1.3, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(0.5, 3.2, 3.2), CFrame.new(0, 2.85, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(0.2, 2.7, 2.7), CFrame.new(0, 3.05, 0) * UP, rgb(110, 190, 255), Enum.Material.Glass)
	add("Ball", Vector3.new(0.6, 0.5, 0.8), Vector3.new(0.9, 3.4, 0), rgb(230, 80, 60)) -- a little bird
end

BUILD["Picnic Table"] = function(add)
	add("Block", Vector3.new(6, 0.4, 3), Vector3.new(0, 2.6, 0), rgb(170, 120, 70), Enum.Material.Wood, true)
	for _, z in { -2.4, 2.4 } do
		add("Seat", Vector3.new(6, 0.4, 1.2), Vector3.new(0, 1.4, z), rgb(170, 120, 70), Enum.Material.Wood)
	end
	for _, x in { -2.4, 2.4 } do
		add("Block", Vector3.new(0.4, 2.6, 5.6), Vector3.new(x, 1.3, 0), rgb(120, 80, 45), Enum.Material.Wood)
	end
	add("Block", Vector3.new(2.4, 0.1, 2.4), Vector3.new(0, 2.85, 0), rgb(230, 50, 50), Enum.Material.Fabric) -- cloth
end

BUILD["String Lights"] = function(add)
	-- Two poles with a line of coloured bulbs between them. Sets placed side
	-- by side join up into one long string.
	local colors = { rgb(255, 60, 60), rgb(255, 210, 60), rgb(80, 220, 110), rgb(80, 160, 255), rgb(230, 110, 255) }
	for _, x in { -3.05, 3.05 } do
		add("Cyl", Vector3.new(7, 0.3, 0.3), CFrame.new(x, 3.5, 0) * UP, rgb(90, 60, 35), Enum.Material.Wood, true)
	end
	add("Block", Vector3.new(6.1, 0.08, 0.08), Vector3.new(0, 6.6, 0), rgb(30, 30, 30))
	for i = 1, 5 do
		local bulb = add("Ball", Vector3.new(0.6, 0.6, 0.6), Vector3.new((i - 3) * 1.1, 6.3, 0), colors[i % #colors + 1], Enum.Material.Neon)
		if i % 3 == 1 then
			local light = Instance.new("PointLight")
			light.Color = bulb.Color
			light.Range = 10
			light.Parent = bulb
		end
	end
end

BUILD["Hammock"] = function(add)
	for _, x in { -3, 3 } do
		add("Cyl", Vector3.new(4.5, 0.4, 0.4), CFrame.new(x, 2.25, 0) * UP, rgb(120, 80, 45), Enum.Material.Wood, true)
	end
	add("Seat", Vector3.new(5.6, 0.3, 2.4), Vector3.new(0, 2, 0), rgb(90, 190, 220), Enum.Material.Fabric)
	for _, x in { -2, 0, 2 } do
		add("Block", Vector3.new(0.5, 0.05, 2.4), Vector3.new(x, 2.18, 0), rgb(250, 250, 250), Enum.Material.Fabric) -- stripes
	end
end

BUILD["Statue"] = function(add)
	-- A proud stone carrot on a pedestal.
	add("Block", Vector3.new(3, 1.6, 3), Vector3.new(0, 0.8, 0), STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(2.2, 1.6, 1.6), CFrame.new(0, 2.7, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(1.6, 1.2, 1.2), CFrame.new(0, 4.4, 0) * UP, STONE, Enum.Material.Marble)
	add("Ball", Vector3.new(1.3, 1.3, 1.3), Vector3.new(0, 5.6, 0), STONE, Enum.Material.Marble)
	for _, x in { -0.4, 0, 0.4 } do
		add("Block", Vector3.new(0.25, 1.3, 0.25), CFrame.new(x, 6.7, 0) * CFrame.Angles(0, 0, -x), STONE, Enum.Material.Marble) -- leaves
	end
end

BUILD["Fountain"] = function(add)
	add("Cyl", Vector3.new(1.2, 6.3, 6.3), CFrame.new(0, 0.6, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(0.3, 5.4, 5.4), CFrame.new(0, 1.15, 0) * UP, rgb(110, 190, 255), Enum.Material.Glass)
	add("Cyl", Vector3.new(3.4, 1, 1), CFrame.new(0, 2.6, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(0.5, 3, 3), CFrame.new(0, 4.4, 0) * UP, STONE, Enum.Material.Marble)
	local spout = add("Ball", Vector3.new(0.8, 0.8, 0.8), Vector3.new(0, 5, 0), rgb(110, 190, 255), Enum.Material.Neon)
	local water = Instance.new("ParticleEmitter")
	water.Color = ColorSequence.new(rgb(170, 220, 255))
	water.Size = NumberSequence.new(0.35)
	water.Lifetime = NumberRange.new(0.9, 1.2)
	water.Speed = NumberRange.new(9, 11)
	water.SpreadAngle = Vector2.new(18, 18)
	water.Acceleration = Vector3.new(0, -26, 0)
	water.Rate = 30
	water.EmissionDirection = Enum.NormalId.Top
	water.Parent = spout
end

-- Where the backyard is: beside the garden, round the ring from it, so it
-- is never between the crops and the Wilds (where attackers come from) and
-- never in the plaza's way. Returns the CFrame of the middle of the lawn.
local function yardFrame(base)
	local c = base.Position
	local flat = Vector3.new(c.X, 0, c.Z)
	local radial = flat.Magnitude > 1 and flat.Unit or Vector3.new(1, 0, 0)
	local side = Vector3.new(-radial.Z, 0, radial.X) -- along the ring
	local reach = math.abs(side.X) * base.Size.X / 2 + math.abs(side.Z) * base.Size.Z / 2
	local depth = Y.Rows * Y.Cell
	local middle = Vector3.new(c.X, c.Y + base.Size.Y / 2, c.Z) + side * (reach + Y.Gap + depth / 2)
	return CFrame.lookAt(middle, middle + side) -- local Z runs away from the garden
end

local function lawnPart(model, size, cf, color, material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Rebuilds the player's backyard and everything standing in it.
-- A copy of a piece standing at the origin, for the mall's window cases:
-- built by the same code as the one in a backyard, so they look identical.
function DecorService.buildModel(name)
	if not BUILD[name] then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = name
	BUILD[name](builder(model, CFrame.new()))
	return model
end

function DecorService.refresh(player)
	if yards[player] then
		yards[player]:Destroy()
		yards[player] = nil
	end
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	ensure(data)
	local base = plot.model.Base
	local model = Instance.new("Model")
	model.Name = "Backyard"
	local frame = yardFrame(base)
	local width, depth = Y.Columns * Y.Cell, Y.Rows * Y.Cell

	-- The lawn, with a white picket border and an opening facing the garden.
	lawnPart(model, Vector3.new(width + 2, 0.3, depth + 2), frame * CFrame.new(0, 0.15 - base.Size.Y, 0), Color3.fromRGB(120, 200, 100), Enum.Material.Grass).Name = "Lawn"
	local white = Color3.fromRGB(250, 250, 250)
	local hx, hz = width / 2 + 1, depth / 2 + 1
	local up = 1.2 - base.Size.Y
	lawnPart(model, Vector3.new(width + 2, 0.5, 0.3), frame * CFrame.new(0, up, -hz), white) -- far side
	lawnPart(model, Vector3.new(0.3, 0.5, depth + 2), frame * CFrame.new(-hx, up, 0), white)
	lawnPart(model, Vector3.new(0.3, 0.5, depth + 2), frame * CFrame.new(hx, up, 0), white)
	for _, sx in { -1, 1 } do -- near side, with a gate gap in the middle
		lawnPart(model, Vector3.new(width / 2 - 3, 0.5, 0.3), frame * CFrame.new(sx * (width / 4 + 2.5), up, hz), white)
	end
	for ix = 0, Y.Columns do
		for _, sz in { -1, 1 } do
			lawnPart(model, Vector3.new(0.5, 2.2, 0.5), frame * CFrame.new(-hx + ix * (width + 2) / Y.Columns, up - 0.2, sz * hz), white)
		end
	end

	standing[player] = {}
	for _, piece in data.yard do
		local item = Decor.ByName[piece.name]
		if item and BUILD[piece.name] and piece.cell >= 1 and piece.cell <= CELLS then
			local column = (piece.cell - 1) % Y.Columns
			local row = (piece.cell - 1) // Y.Columns
			local spot = frame * CFrame.new((column - (Y.Columns - 1) / 2) * Y.Cell, -base.Size.Y + 0.3, (row - (Y.Rows - 1) / 2) * Y.Cell)
			local at = spot * CFrame.new(0, -0.5, 0)
			local built = Instance.new("Model")
			built.Name = piece.name
			if piece.broken then
				at = at * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(78)) -- knocked flat
			end
			local ok, err = pcall(BUILD[piece.name], builder(built, at))
			if not ok then
				warn("[DecorService] could not build", piece.name, err)
			end
			if piece.broken then
				for _, p in built:GetDescendants() do
					if p:IsA("BasePart") then
						p.CanCollide = false
						p.Color = p.Color:Lerp(Color3.fromRGB(90, 80, 70), 0.45)
						if p.Material == Enum.Material.Neon then
							p.Material = Enum.Material.SmoothPlastic
						end
						if p:IsA("Seat") then
							p.Disabled = true
						end
					elseif p:IsA("PointLight") or p:IsA("ParticleEmitter") then
						p.Enabled = false
					end
				end
				-- Free fix, right at the piece. Only the owner can use it.
				local fixSpot = Instance.new("Part")
				fixSpot.Name = "FixSpot"
				fixSpot.Anchored = true
				fixSpot.CanCollide = false
				fixSpot.CanQuery = false
				fixSpot.Transparency = 1
				fixSpot.Size = Vector3.new(1, 1, 1)
				fixSpot.Position = spot.Position + Vector3.new(0, 2, 0)
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = "Fix"
				prompt.ObjectText = "Broken " .. piece.name
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 8
				prompt.RequiresLineOfSight = false
				prompt.Parent = fixSpot
				prompt.Triggered:Connect(function(who)
					if who ~= player then
						notify(who, "Only the owner can fix this.")
						return
					end
					if piece.broken then
						piece.broken = false
						notify(player, ("%s fixed!"):format(piece.name), Color3.fromRGB(120, 255, 120))
						DecorService.refresh(player)
						onChanged(player)
					end
				end)
				fixSpot.Parent = built
			else
				standing[player][piece] = spot.Position
			end
			built.Parent = model
		end
	end
	model.Parent = plot.model
	yards[player] = model
end

-- The store's buttons. `action` is "buy" (place one more: from storage if
-- there is one, otherwise bought with Coins), "store" (put one away) or
-- "fixall" (fix every broken piece for a few Coins each).
function DecorService.buy(player, name, action)
	local data = DataService.get(player)
	if not data then
		return
	end
	ensure(data)
	if action == "fixall" then
		local broken = 0
		for _, piece in data.yard do
			if piece.broken then
				broken += 1
			end
		end
		local cost = broken * Decor.RemoteFixCost
		if broken == 0 then
			return
		end
		if data.coins < cost then
			notify(player, "Not enough Coins. Fixing at your backyard is free: walk up to a piece and tap Fix.", Color3.fromRGB(255, 200, 120))
			return
		end
		data.coins -= cost
		for _, piece in data.yard do
			piece.broken = false
		end
		notify(player, "Everything in your backyard is fixed!", Color3.fromRGB(120, 255, 120))
		DecorService.refresh(player)
		onChanged(player)
		return
	end
	local item = typeof(name) == "string" and Decor.ByName[name] or nil
	if not item then
		return
	end
	if action == "store" then
		for i = #data.yard, 1, -1 do
			if data.yard[i].name == name then
				table.remove(data.yard, i)
				data.decorStored[name] = (data.decorStored[name] or 0) + 1
				DecorService.refresh(player)
				onChanged(player)
				return
			end
		end
		return
	end
	local cell = freeCell(data)
	if not cell then
		notify(player, "Your backyard is full! Put something into storage first.", Color3.fromRGB(255, 200, 120))
		return
	end
	if (data.decorStored[name] or 0) > 0 then
		data.decorStored[name] -= 1
	elseif item.earn then
		notify(player, ("The %s is earned, not sold: %s in the Wilds."):format(name, item.earn:lower()), Color3.fromRGB(200, 255, 120))
		return
	else
		if data.coins < item.cost then
			notify(player, ("The %s costs %d Coins."):format(name, item.cost), Color3.fromRGB(255, 120, 120))
			return
		end
		data.coins -= item.cost
		notify(player, ("%s delivered to your backyard!"):format(name), Color3.fromRGB(120, 255, 200), true)
	end
	table.insert(data.yard, { name = name, cell = cell, broken = false })
	DecorService.refresh(player)
	onChanged(player)
end

function DecorService.view(player)
	local data = DataService.get(player)
	local view = { placed = {}, stored = {}, broken = 0, free = CELLS, cells = CELLS }
	if not data then
		return view
	end
	ensure(data)
	for _, piece in data.yard do
		view.placed[piece.name] = (view.placed[piece.name] or 0) + 1
		view.free -= 1
		if piece.broken then
			view.broken += 1
		end
	end
	view.stored = data.decorStored
	return view
end

-- Attackers smash any piece they get close to.
local function smashTick()
	for player, pieces in standing do
		if next(pieces) then
			local attackers = BugService.bugPositions(player)
			local smashed = nil
			if #attackers > 0 then
				for piece, position in pieces do
					for _, at in attackers do
						if (at - position).Magnitude <= Decor.SmashRange then
							piece.broken = true
							smashed = piece.name
							-- Crash!
							local boom = Instance.new("Explosion")
							boom.BlastPressure = 0
							boom.BlastRadius = 0
							boom.DestroyJointRadiusPercent = 0
							boom.Position = position + Vector3.new(0, 2, 0)
							boom.Parent = workspace
							break
						end
					end
				end
			end
			if smashed then
				notify(player, ("CRASH! Attackers smashed your %s. Walk up to it and tap Fix (free)."):format(smashed), Color3.fromRGB(255, 150, 90), true)
				DecorService.refresh(player)
				onChanged(player)
			end
		end
	end
end

function DecorService.removePlayer(player)
	standing[player] = nil
	if yards[player] then
		yards[player]:Destroy()
		yards[player] = nil
	end
end

function DecorService.start(deps, plotService, bugService)
	BugService = bugService
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(smashTick)
			if not ok then
				warn("[DecorService]", err)
			end
		end
	end)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PlotService = plotService
end

return DecorService
