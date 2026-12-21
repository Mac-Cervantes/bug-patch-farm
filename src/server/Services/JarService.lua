-- Bug trophy jars. Every defeated attacker has a small chance of being
-- caught in a jar. Jars sit on a shelf beside the player's garden, one spot
-- for every attacker type in every theme, so it is a collection to fill.
-- Earned only by playing: nothing here is sold.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bugs = require(ReplicatedStorage.Shared.Bugs)

local JarService = {}

local DataService, notify, announce, PlotService
local rng = Random.new()
local shelves = {} -- [Player] = Model
local KINDS = { "Aphid", "Locust", "Beetle", "Hornet" }

local function total()
	return #Bugs.Themes * #KINDS
end

local function count(data)
	local n = 0
	for _ in data.jars or {} do
		n += 1
	end
	return n
end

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

local function build(player)
	local old = shelves[player]
	if old then
		old:Destroy()
		shelves[player] = nil
	end
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	data.jars = data.jars or {}
	local base = plot.model.Base
	-- The shelf stands just outside the garden's left side.
	local origin = base.Position + Vector3.new(-base.Size.X / 2 - 6, 0, 0)
	local model = Instance.new("Model")
	model.Name = "TrophyShelf"
	local depth = #Bugs.Themes * 2.2 + 1
	for row = 1, #KINDS do
		part(model, { Name = "Board", Size = Vector3.new(1.6, 0.25, depth), Position = origin + Vector3.new(0, row * 2, 0), Color = Color3.fromRGB(120, 85, 55), Material = Enum.Material.Wood })
	end
	for _, side in { -1, 1 } do
		part(model, { Name = "Side", Size = Vector3.new(1.6, #KINDS * 2 + 1.5, 0.3), Position = origin + Vector3.new(0, (#KINDS * 2 + 1.5) / 2, side * depth / 2), Color = Color3.fromRGB(95, 65, 40), Material = Enum.Material.Wood })
	end
	for t, theme in Bugs.Themes do
		for k, kind in KINDS do
			local spot = origin + Vector3.new(0, k * 2 + 0.85, (t - (#Bugs.Themes + 1) / 2) * 2.2)
			local caught = data.jars[theme.name .. ":" .. kind]
			part(model, { Name = "Jar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 1.2, 1.2), CFrame = CFrame.new(spot) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Glass, Transparency = caught and 0.6 or 0.85 })
			part(model, { Name = "Lid", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1.25, 1.25), CFrame = CFrame.new(spot + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(190, 150, 60), Material = Enum.Material.Metal, Transparency = caught and 0 or 0.6 })
			if caught then
				local look = theme.looks[kind]
				part(model, { Name = look.name, Shape = Enum.PartType.Ball, Size = Vector3.new(0.8, 0.8, 0.8), Position = spot - Vector3.new(0, 0.15, 0), Color = look.color, Material = Enum.Material.SmoothPlastic })
			end
		end
	end
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromScale(12, 1.8)
	sign.StudsOffset = Vector3.new(0, #KINDS * 2 + 3.5, 0)
	sign.MaxDistance = 24 -- only when you walk up to the shelf
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 230, 150)
	text.TextStrokeTransparency = 0.2
	text.Text = ("Trophy Jars  %d / %d"):format(count(data), total())
	text.Parent = sign
	local anchor = part(model, { Name = "SignAnchor", Size = Vector3.new(0.2, 0.2, 0.2), Position = origin, Transparency = 1 })
	sign.Parent = anchor
	model.Parent = plot.model
	shelves[player] = model
end

JarService.addPlayer = build

function JarService.removePlayer(player)
	local shelf = shelves[player]
	if shelf then
		shelf:Destroy()
		shelves[player] = nil
	end
end

-- Called by BugService whenever an attacker is defeated in a real attack.
function JarService.onDefeat(player, themeName, kind, lookName)
	local data = DataService.get(player)
	if not data or rng:NextNumber() >= Bugs.JarChance then
		return
	end
	data.jars = data.jars or {}
	local key = themeName .. ":" .. kind
	if data.jars[key] then
		return
	end
	data.jars[key] = true
	local have, all = count(data), total()
	notify(player, ("You caught a %s in a jar! %d of %d trophies."):format(lookName, have, all), Color3.fromRGB(255, 230, 150), true)
	if have == all then
		announce(("%s filled every Trophy Jar!"):format(player.DisplayName), Color3.fromRGB(255, 215, 0))
	end
	build(player)
end

function JarService.start(deps, plotService)
	DataService = deps.DataService
	notify = deps.notify
	announce = deps.announce
	PlotService = plotService
end

return JarService
