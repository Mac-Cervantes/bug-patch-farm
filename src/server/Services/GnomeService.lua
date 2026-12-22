-- Garden gnomes (see shared/Gnomes.lua): a row of collectible statues beside
-- each garden that hop to life and throw sparks at attackers.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Gnomes = require(ReplicatedStorage.Shared.Gnomes)

local GnomeService = {}

local DataService, onChanged, notify, announce, PlotService, BugService
local rows = {} -- [Player] = { model = Model, gnomes = { { root, home, info, copies } } }
local rng = Random.new()

local SKIN = Color3.fromRGB(255, 205, 170)
local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder upright

local function ensure(data)
	if not data.gnomes then
		data.gnomes = { [Gnomes.Starter] = 1 } -- everyone starts with one
	end
end

local function bit(model, root, shape, size, offset, color, material)
	local p = Instance.new("Part")
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if root then
		p.Massless = true
		p.CFrame = root.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
	else
		p.Anchored = true
		p.CFrame = offset
	end
	p.Parent = model
	return p
end

-- A gnome about 4 studs tall, standing at `foot` and facing `facing`.
local function buildGnome(model, info, copies, foot, facing)
	local material = info.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local home = CFrame.lookAt(foot + Vector3.new(0, 1, 0), foot + Vector3.new(0, 1, 0) + facing)
	local root = bit(model, nil, "Cyl", Vector3.new(2, 1.7, 1.7), home * UP, info.coat, material) -- coat
	root.Name = info.name
	local function add(shape, size, offset, color, mat)
		return bit(model, root, shape, size, UP:Inverse() * offset, color, mat)
	end
	add("Ball", Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, 1.6, 0), SKIN) -- head
	add("Ball", Vector3.new(1.2, 1.3, 0.8), CFrame.new(0, 1.1, -0.5), Color3.fromRGB(250, 250, 250)) -- beard
	add("Ball", Vector3.new(0.35, 0.35, 0.35), CFrame.new(0, 1.65, -0.78), Color3.fromRGB(255, 160, 140)) -- nose
	for _, side in { -1, 1 } do
		add("Ball", Vector3.new(0.2, 0.2, 0.2), CFrame.new(side * 0.3, 1.9, -0.68), Color3.new(0, 0, 0)) -- eyes
	end
	-- Pointy hat: three shrinking rings and a tip.
	add("Cyl", Vector3.new(0.6, 1.5, 1.5), CFrame.new(0, 2.4, 0) * UP, info.hat, material)
	add("Cyl", Vector3.new(0.6, 1.05, 1.05), CFrame.new(0, 2.95, 0) * UP, info.hat, material)
	add("Cyl", Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 3.45, 0) * UP, info.hat, material)
	add("Ball", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0, 3.85, 0), info.hat, material)
	-- Name and stars, readable only up close.
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(120, 22)
	tag.StudsOffset = Vector3.new(0, 5.4, 0)
	tag.MaxDistance = 26
	tag.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 230, 120)
	label.TextStrokeTransparency = 0.3
	label.Text = string.rep("⭐", math.clamp(copies, 1, Gnomes.MaxStars))
	label.Parent = tag
	tag.Parent = root
	return root, root.CFrame
end

-- A gnome standing at the origin, for the mall's window cases.
function GnomeService.buildModel(info)
	local model = Instance.new("Model")
	model.Name = info.name
	buildGnome(model, info, 1, Vector3.zero, Vector3.new(0, 0, -1))
	return model
end

-- Rebuilds the player's gnome row, outside the right side of their garden.
function GnomeService.refresh(player)
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if rows[player] then
		rows[player].model:Destroy()
		rows[player] = nil
	end
	if not Gnomes.Enabled or not plot or not data then
		return
	end
	ensure(data)
	local base = plot.model.Base
	local model = Instance.new("Model")
	model.Name = "Gnomes"
	local row = { model = model, gnomes = {} }
	local owned = {}
	for _, info in Gnomes.List do
		if (data.gnomes[info.name] or 0) > 0 then
			table.insert(owned, info)
		end
	end
	local x = base.Position.X + base.Size.X / 2 + 6
	local top = base.Position.Y + base.Size.Y / 2
	for i, info in owned do
		local z = base.Position.Z + (i - (#owned + 1) / 2) * 3.4
		local copies = data.gnomes[info.name]
		local root, home = buildGnome(model, info, copies, Vector3.new(x, top, z), Vector3.new(-1, 0, 0))
		table.insert(row.gnomes, { root = root, home = home, info = info, copies = copies })
	end
	model.Parent = plot.model
	rows[player] = row
end

function GnomeService.give(player, info, how)
	local data = DataService.get(player)
	if not Gnomes.Enabled or not data then
		return
	end
	ensure(data)
	local had = data.gnomes[info.name] or 0
	data.gnomes[info.name] = had + 1
	GnomeService.refresh(player)
	local text = had == 0 and ("New gnome: %s! It guards your garden."):format(info.name) or ("%s got stronger! (%d of %d stars)"):format(info.name, math.min(had + 1, Gnomes.MaxStars), Gnomes.MaxStars)
	notify(player, (how and (how .. " ") or "") .. text, Color3.fromRGB(255, 230, 120), true)
	if had == 0 and (info.rarity == "Epic" or info.rarity == "Legendary") then
		announce(("%s found a %s!"):format(player.DisplayName, info.name), Color3.fromRGB(255, 230, 120))
	end
	onChanged(player)
end

-- An attacker was defeated: a small chance it leaves a gnome behind.
function GnomeService.onDefeat(player)
	if Gnomes.Enabled and rng:NextNumber() < Gnomes.DropChance then
		GnomeService.give(player, Gnomes.roll(rng), "An attacker dropped a gnome!")
	end
end

-- Gnome Crate: one gnome for Coins.
function GnomeService.buyCrate(player)
	local data = DataService.get(player)
	if not Gnomes.Enabled or not data then
		return
	end
	if data.coins < Gnomes.CrateCost then
		notify(player, ("A Gnome Crate costs %d Coins."):format(Gnomes.CrateCost), Color3.fromRGB(255, 120, 120))
		return
	end
	data.coins -= Gnomes.CrateCost
	GnomeService.give(player, Gnomes.roll(rng))
end

function GnomeService.view(player)
	local data = DataService.get(player)
	if not data then
		return { owned = {} }
	end
	ensure(data)
	return { owned = data.gnomes }
end

function GnomeService.removePlayer(player)
	if rows[player] then
		rows[player].model:Destroy()
		rows[player] = nil
	end
end

local hop = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)

local function fight()
	for player, row in rows do
		for _, gnome in row.gnomes do
			local from = gnome.home.Position + Vector3.new(0, 2.5, 0)
			local hit = BugService.gnomeStrike(player, from, Gnomes.damage(gnome.info, gnome.copies))
			if not hit then
				break -- no attackers in this garden
			end
			-- Hop, and throw a spark.
			gnome.root.CFrame = gnome.home
			TweenService:Create(gnome.root, hop, { CFrame = gnome.home + Vector3.new(0, 1.6, 0) }):Play()
			local distance = (hit - from).Magnitude
			local spark = Instance.new("Part")
			spark.Anchored = true
			spark.CanCollide = false
			spark.CanQuery = false
			spark.Material = Enum.Material.Neon
			spark.Color = gnome.info.hat
			spark.Size = Vector3.new(0.25, 0.25, distance)
			spark.CFrame = CFrame.lookAt(from, hit) * CFrame.new(0, 0, -distance / 2)
			spark.Parent = row.model
			Debris:AddItem(spark, 0.15)
		end
	end
end

function GnomeService.start(deps, plotService, bugService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	PlotService = plotService
	BugService = bugService
	task.spawn(function()
		while true do
			task.wait(Gnomes.HitEvery)
			local ok, err = pcall(fight)
			if not ok then
				warn("[GnomeService]", err)
			end
		end
	end)
end

return GnomeService
