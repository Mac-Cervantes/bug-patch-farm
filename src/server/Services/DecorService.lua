-- Garden furniture and decor (see shared/Decor.lua). Looks only. Only the
-- owner can buy, show or put away the pieces in their garden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Decor = require(ReplicatedStorage.Shared.Decor)

local DecorService = {}

local DataService, onChanged, notify, PlotService, BugService
local yards = {} -- [Player] = Model
local standing = {} -- [Player] = { [name] = Vector3 } pieces that can still be smashed

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function ensure(data)
	data.decor = data.decor or {} -- [name] = true (shown), false (put away) or "broken"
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

local BUILD = {}

BUILD["Pink Flamingo"] = function(add)
	local pink = rgb(255, 120, 170)
	add("Block", Vector3.new(0.15, 2.4, 0.15), Vector3.new(0, 1.2, 0), rgb(240, 200, 90))
	add("Ball", Vector3.new(1.3, 1.1, 1.8), Vector3.new(0, 2.8, 0), pink)
	add("Block", Vector3.new(0.3, 1.5, 0.3), CFrame.new(0, 3.7, -0.8) * CFrame.Angles(math.rad(-20), 0, 0), pink)
	add("Ball", Vector3.new(0.6, 0.6, 0.6), Vector3.new(0, 4.5, -1.1), pink)
	add("Block", Vector3.new(0.2, 0.2, 0.6), Vector3.new(0, 4.4, -1.5), rgb(30, 30, 30))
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
	add("Cyl", Vector3.new(0.5, 1.4, 1.4), CFrame.new(0, 0.25, 0) * UP, rgb(40, 40, 45), Enum.Material.Metal)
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
	-- Two poles with a line of coloured bulbs between them.
	local colors = { rgb(255, 60, 60), rgb(255, 210, 60), rgb(80, 220, 110), rgb(80, 160, 255), rgb(230, 110, 255) }
	for _, x in { -9, 9 } do
		add("Cyl", Vector3.new(7, 0.3, 0.3), CFrame.new(x, 3.5, 0) * UP, rgb(90, 60, 35), Enum.Material.Wood, true)
	end
	add("Block", Vector3.new(18, 0.08, 0.08), Vector3.new(0, 6.6, 0), rgb(30, 30, 30))
	for i = 1, 8 do
		local bulb = add("Ball", Vector3.new(0.6, 0.6, 0.6), Vector3.new(-9 + i * 2, 6.3, 0), colors[i % #colors + 1], Enum.Material.Neon)
		if i % 3 == 1 then
			local light = Instance.new("PointLight")
			light.Color = bulb.Color
			light.Range = 10
			light.Parent = bulb
		end
	end
end

BUILD["Hammock"] = function(add)
	for _, x in { -3.5, 3.5 } do
		add("Cyl", Vector3.new(4.5, 0.4, 0.4), CFrame.new(x, 2.25, 0) * UP, rgb(120, 80, 45), Enum.Material.Wood, true)
	end
	add("Seat", Vector3.new(6.4, 0.3, 2.4), Vector3.new(0, 2, 0), rgb(90, 190, 220), Enum.Material.Fabric)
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
	add("Cyl", Vector3.new(1.2, 8, 8), CFrame.new(0, 0.6, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(0.3, 7, 7), CFrame.new(0, 1.15, 0) * UP, rgb(110, 190, 255), Enum.Material.Glass)
	add("Cyl", Vector3.new(3.4, 1, 1), CFrame.new(0, 2.6, 0) * UP, STONE, Enum.Material.Marble, true)
	add("Cyl", Vector3.new(0.5, 3.6, 3.6), CFrame.new(0, 4.4, 0) * UP, STONE, Enum.Material.Marble)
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

-- Rebuilds the pieces behind the player's garden.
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
	model.Name = "Decor"
	local ground = base.Position.Y + base.Size.Y / 2
	local back = base.Position.Z - base.Size.Z / 2
	standing[player] = {}
	for _, item in Decor.List do
		local value = data.decor[item.name]
		if (value == true or value == "broken") and BUILD[item.name] then
			local column, row = item.slot[1], item.slot[2]
			local x = base.Position.X + (column - 3) * 7
			-- Row 0 is right at the garden's back edge; rows 1 and 2 step away from it.
			local z = back - 3 - row * 6.5
			local at = CFrame.new(x, ground - 0.5, z) * CFrame.Angles(0, math.pi, 0) -- facing the garden
			local piece = Instance.new("Model")
			piece.Name = item.name
			if value == "broken" then
				at = at * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(78)) -- knocked flat
			end
			local ok, err = pcall(BUILD[item.name], builder(piece, at))
			if not ok then
				warn("[DecorService] could not build", item.name, err)
			end
			if value == "broken" then
				for _, p in piece:GetDescendants() do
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
				local spot = Instance.new("Part")
				spot.Name = "FixSpot"
				spot.Anchored = true
				spot.CanCollide = false
				spot.CanQuery = false
				spot.Transparency = 1
				spot.Size = Vector3.new(1, 1, 1)
				spot.Position = Vector3.new(x, ground + 2, z)
				local prompt = Instance.new("ProximityPrompt")
				prompt.ActionText = "Fix"
				prompt.ObjectText = "Broken " .. item.name
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 10
				prompt.RequiresLineOfSight = false
				prompt.Parent = spot
				prompt.Triggered:Connect(function(who)
					if who ~= player then
						notify(who, "Only the owner can fix this.")
						return
					end
					local now = DataService.get(player)
					if now and now.decor and now.decor[item.name] == "broken" then
						now.decor[item.name] = true
						notify(player, ("%s fixed!"):format(item.name), Color3.fromRGB(120, 255, 120))
						DecorService.refresh(player)
						onChanged(player)
					end
				end)
				spot.Parent = piece
			else
				standing[player][item.name] = Vector3.new(x, ground, z)
			end
			piece.Parent = model
		end
	end
	model.Parent = plot.model
	yards[player] = model
end

-- The store's button: buys the piece, or shows it / puts it away if owned.
function DecorService.buy(player, name)
	local data = DataService.get(player)
	local item = typeof(name) == "string" and Decor.ByName[name] or nil
	if not data or not item then
		return
	end
	ensure(data)
	if data.decor[name] == nil then
		if data.coins < item.cost then
			notify(player, ("The %s costs %d Coins."):format(name, item.cost), Color3.fromRGB(255, 120, 120))
			return
		end
		data.coins -= item.cost
		data.decor[name] = true
		notify(player, ("%s delivered! It is behind your garden."):format(name), Color3.fromRGB(120, 255, 200), true)
	elseif data.decor[name] == "broken" then
		-- Fixing from the store costs a few Coins; at the piece it is free.
		if data.coins < Decor.RemoteFixCost then
			notify(player, "Not enough Coins. Fixing it at your garden is free: walk up to it and tap Fix.", Color3.fromRGB(255, 200, 120))
			return
		end
		data.coins -= Decor.RemoteFixCost
		data.decor[name] = true
		notify(player, ("%s fixed!"):format(name), Color3.fromRGB(120, 255, 120))
	else
		data.decor[name] = not data.decor[name]
	end
	DecorService.refresh(player)
	onChanged(player)
end

function DecorService.view(player)
	local data = DataService.get(player)
	if not data then
		return {}
	end
	ensure(data)
	return data.decor
end

-- Attackers smash any piece they get close to.
local function smashTick()
	for player, pieces in standing do
		if next(pieces) then
			local data = DataService.get(player)
			local attackers = BugService.bugPositions(player)
			local smashed = nil
			if data and data.decor and #attackers > 0 then
				for name, position in pieces do
					for _, at in attackers do
						if (at - position).Magnitude <= Decor.SmashRange then
							data.decor[name] = "broken"
							smashed = name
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
