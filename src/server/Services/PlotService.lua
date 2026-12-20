-- Garden plots: assigns one plot per player, handles planting, growing
-- (including offline growth, since timers use os.time()) and harvesting.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Seeds = require(ReplicatedStorage.Shared.Seeds)
local CropModels = require(ReplicatedStorage.Shared.CropModels)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local World = require(script.Parent.World)

local PlotService = {}

local rng = Random.new()
local plots = {} -- list of { model, owner, tiles = { {part, prompt, index} } }
local plotOf = {} -- [Player] = plot

local DataService, onChanged, notify, announce, track

local COLS, ROWS = 3, 4
local TILE, GAP = 8, 3
local EMPTY_COLOR = Color3.fromRGB(110, 75, 45)

local function formatTime(seconds)
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 3600 then
		return ("%dh %02dm"):format(seconds // 3600, (seconds % 3600) // 60)
	end
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function buildPlot(index, center, folder)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index

	local width = COLS * TILE + (COLS + 1) * GAP
	local depth = ROWS * TILE + (ROWS + 1) * GAP
	local base = World.part({
		Name = "Base",
		Size = Vector3.new(width, 1, depth),
		Position = center + Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(80, 140, 60),
		Material = Enum.Material.Grass,
	})
	base.Parent = model
	local sign = World.label(base, "Empty plot", Color3.new(1, 1, 1), 9, 20, 3, 160)
	sign.Name = "OwnerSign"

	local plot = { model = model, owner = nil, tiles = {}, sign = sign }
	local i = 0
	for row = 0, ROWS - 1 do
		for col = 0, COLS - 1 do
			i += 1
			local x = -width / 2 + GAP + TILE / 2 + col * (TILE + GAP)
			local z = -depth / 2 + GAP + TILE / 2 + row * (TILE + GAP)
			local tile = World.part({
				Name = "Tile" .. i,
				Size = Vector3.new(TILE, 1, TILE),
				Position = center + Vector3.new(x, 1.1, z),
				Color = EMPTY_COLOR,
				Material = Enum.Material.Ground,
			})
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Plant"
			prompt.ObjectText = "Soil"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = tile
			tile.Parent = model
			local entry = { part = tile, prompt = prompt, index = i }
			table.insert(plot.tiles, entry)
			prompt.Triggered:Connect(function(player)
				PlotService.onTile(player, plot, entry)
			end)
		end
	end

	model.Parent = folder
	return plot
end

local function clearVisual(entry)
	local plant = entry.part:FindFirstChild("Plant")
	if plant then
		plant:Destroy()
	end
	entry.prompt.ActionText = "Plant"
	entry.prompt.ObjectText = "Soil"
end

local function updateVisual(entry, tileData, now)
	if not tileData then
		clearVisual(entry)
		return
	end
	local info = Seeds.get(tileData.seed)
	if not info then
		return
	end
	local growTime = tileData.growTime or info.growTime
	local progress = math.clamp((now - tileData.plantedAt) / growTime, 0, 1)

	local plant = entry.part:FindFirstChild("Plant")
	if not plant then
		-- A model shaped like the real crop (see CropModels).
		local built, model = pcall(CropModels.build, tileData.seed)
		if built and typeof(model) == "Instance" and model:FindFirstChild("Root") then
			plant = model
		else
			plant = Instance.new("Model")
			plant.Name = "Plant"
			local root = World.part({ Name = "Root", Size = Vector3.new(1, 1, 1), Position = Vector3.new(0, 0.5, 0), Transparency = 1, CanCollide = false })
			root.Parent = plant
			local ball = World.part({ Shape = Enum.PartType.Ball, Size = Vector3.new(5, 5, 5), Position = Vector3.new(0, 2.5, 0), Color = info.color, CanCollide = false })
			ball.Parent = plant
			plant.WorldPivot = CFrame.new(0, 0, 0)
		end
		local gui = World.label(plant.Root, "", Color3.new(1, 1, 1), 3, 5, 1, 40)
		gui.Name = "Timer"
		plant.Parent = entry.part
		plant:PivotTo(CFrame.new(entry.part.Position + Vector3.new(0, entry.part.Size.Y / 2, 0)))
	end
	-- Grows from a sprout to full size. Only rescale when it visibly changed.
	local scale = math.floor((0.25 + progress * 0.75) * 40 + 0.5) / 40
	if plant:GetAttribute("Scale") ~= scale then
		plant:SetAttribute("Scale", scale)
		plant:ScaleTo(scale)
		plant.Root.Timer.StudsOffset = Vector3.new(0, 1.5 + 6.5 * scale, 0)
	end

	local timer = plant.Root.Timer.Text
	if progress >= 1 then
		if entry.prompt.ActionText ~= "Harvest" and entry.owner then
			onChanged(entry.owner)
		end
		timer.Text = tileData.seed .. "  Ready!"
		timer.TextColor3 = Color3.fromRGB(120, 255, 120)
		entry.prompt.ActionText = "Harvest"
		-- Ripe plants get sparkles, not a blinding glow.
		if not plant.Root:FindFirstChild("Ripe") then
			local sparkles = Instance.new("Sparkles")
			sparkles.Name = "Ripe"
			sparkles.SparkleColor = Color3.fromRGB(255, 255, 200)
			sparkles.Parent = plant.Root
		end
	else
		timer.Text = ("%s  %s"):format(tileData.seed, formatTime(growTime * (1 - progress)))
		timer.TextColor3 = Color3.new(1, 1, 1)
		entry.prompt.ActionText = "Growing..."
	end
	entry.prompt.ObjectText = tileData.seed
end

local LOCKED_COLOR = Color3.fromRGB(70, 70, 78)
local NEXT_COLOR = Color3.fromRGB(190, 160, 60)

local function coinText(n)
	if n >= 1e6 then
		return ("%gM"):format(n / 1e6)
	elseif n >= 1e3 then
		return ("%gK"):format(n / 1e3)
	end
	return tostring(n)
end

-- Locked tiles are grey stone. The next one for sale is gold and has a Buy
-- prompt; the ones after it can't be used yet.
local function applyLock(entry, soil)
	local part, prompt = entry.part, entry.prompt
	if entry.index <= soil then
		part.Color = EMPTY_COLOR
		part.Material = Enum.Material.Ground
		prompt.Enabled = true
	elseif entry.index == soil + 1 then
		part.Color = NEXT_COLOR
		part.Material = Enum.Material.Sand
		prompt.Enabled = true
		prompt.ActionText = ("Buy for %s Coins"):format(coinText(GameConfig.SoilCosts[entry.index] or 0))
		prompt.ObjectText = "More soil"
	else
		part.Color = LOCKED_COLOR
		part.Material = Enum.Material.Slate
		prompt.Enabled = false
	end
end

function PlotService.refreshPlot(plot)
	local data = plot.owner and DataService.get(plot.owner)
	local now = os.time()
	local soil = data and data.soil or #plot.tiles
	for _, entry in plot.tiles do
		entry.owner = plot.owner
		updateVisual(entry, data and data.tiles[tostring(entry.index)], now)
		applyLock(entry, soil)
	end
end

-- Players never have to pick a seed by hand: if nothing valid is selected,
-- the first seed they own is selected for them.
function PlotService.ensureSeed(player, data)
	local seedName = player:GetAttribute("SelectedSeed")
	if seedName and (data.seeds[seedName] or 0) > 0 then
		return seedName
	end
	seedName = nil
	for _, name in Seeds.Order do
		if (data.seeds[name] or 0) > 0 then
			seedName = name
			break
		end
	end
	player:SetAttribute("SelectedSeed", seedName)
	return seedName
end

local function plant(player, data, entry)
	local seedName = PlotService.ensureSeed(player, data)
	if not seedName then
		notify(player, "No seeds left! Buy more at the Seed Shop.", Color3.fromRGB(255, 200, 120))
		return
	end
	data.seeds[seedName] -= 1
	if data.seeds[seedName] <= 0 then
		data.seeds[seedName] = nil
	end
	-- Grow-speed boosts are locked in at planting time.
	local growSpeed = PlotService.getBoosts(player).growSpeed
	local growTime = math.max(1, math.floor(Seeds.get(seedName).growTime / (1 + growSpeed)))
	data.tiles[tostring(entry.index)] = { seed = seedName, plantedAt = os.time(), growTime = growTime }
	updateVisual(entry, data.tiles[tostring(entry.index)], os.time())
	track(player, "plant", 1)
	onChanged(player)
end

local function harvest(player, data, entry, tileData)
	local info = Seeds.get(tileData.seed)
	if os.time() - tileData.plantedAt < (tileData.growTime or info.growTime) then
		return
	end
	if #data.backpack >= PlotService.backpackSize(player) then
		notify(player, "Backpack full! Sell your crops at the Market.", Color3.fromRGB(255, 120, 120))
		return
	end

	local size = GameConfig.SizeMin + rng:NextNumber() * (GameConfig.SizeMax - GameConfig.SizeMin)
	-- Pet luck and weather boosts multiply together.
	local luck = table.clone(PlotService.getBoosts(player).luck)
	for name, mult in PlotService.weatherBoost() or {} do
		luck[name] = (luck[name] or 1) * mult
	end
	local mutations, multiplier = Mutations.roll(rng, GameConfig.isSwarmWeekend(os.time()), luck)
	local value = math.floor(info.sellValue * size * multiplier)
	table.insert(data.backpack, {
		seed = tileData.seed,
		size = math.floor(size * 100) / 100,
		mutations = mutations,
		value = value,
	})
	data.tiles[tostring(entry.index)] = nil
	data.stats.harvested += 1

	local newFinds = {}
	if not data.collection[tileData.seed] then
		data.collection[tileData.seed] = true
		table.insert(newFinds, tileData.seed)
	end
	for _, m in mutations do
		local k = tileData.seed .. ":" .. m
		if not data.collection[k] then
			data.collection[k] = true
			table.insert(newFinds, m .. " " .. tileData.seed)
		end
	end

	clearVisual(entry)
	track(player, "harvest", 1)
	if #mutations > 0 then
		track(player, "mutation", 1)
	end
	if table.find({ "Rare", "Epic", "Legendary", "Mythic" }, info.rarity) then
		track(player, "rare", 1)
	end
	onChanged(player)

	local label = (#mutations > 0 and table.concat(mutations, " ") .. " " or "") .. tileData.seed
	notify(player, ("Harvested %s (%s Coins)"):format(label, value), info and Seeds.RarityColors[info.rarity])
	if #newFinds > 0 then
		notify(player, "New in your Collection: " .. table.concat(newFinds, ", "), Color3.fromRGB(255, 220, 120))
	end
	-- Server-wide shout for the rare stuff: makes everyone want one.
	for _, m in mutations do
		if Mutations.ByName[m].multiplier >= 15 then
			announce(("%s grew a %s %s!"):format(player.DisplayName, m, tileData.seed), Mutations.ByName[m].color)
			break
		end
	end
end

function PlotService.onTile(player, plot, entry)
	if plot.owner ~= player then
		notify(player, "That's not your plot.")
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	local tileData = data.tiles[tostring(entry.index)]
	if tileData then
		harvest(player, data, entry, tileData)
	elseif entry.index > data.soil then
		-- Locked soil: only the next tile can be bought.
		if entry.index ~= data.soil + 1 then
			return
		end
		local cost = GameConfig.SoilCosts[entry.index]
		if not cost then
			return
		end
		if data.coins < cost then
			notify(player, ("You need %s Coins for more soil."):format(coinText(cost)), Color3.fromRGB(255, 200, 120))
			return
		end
		data.coins -= cost
		data.soil += 1
		PlotService.refreshPlot(plot)
		notify(player, ("New soil unlocked! You have %d of %d."):format(data.soil, #plot.tiles), Color3.fromRGB(120, 255, 120), true)
		onChanged(player)
	else
		plant(player, data, entry)
	end
end

-- Hooks for gamepasses (milestone 4). Defaults for now.
function PlotService.backpackSize(_player)
	return GameConfig.BackpackSize
end

-- Replaced by Main with WeatherService.mutationBoost.
function PlotService.weatherBoost()
	return nil
end

-- Replaced by Main with PetService.getBoosts.
function PlotService.getBoosts(_player)
	return { growSpeed = 0, guard = 0, luck = {} }
end

function PlotService.sellAll(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if #data.backpack == 0 then
		notify(player, "Your backpack is empty. Harvest some crops first!")
		return
	end
	local total = 0
	for _, crop in data.backpack do
		total += crop.value
	end
	-- Pet Abilities like Coin Sniffer raise the sale price.
	local bonus = PlotService.getBoosts(player).sell or 0
	total = math.floor(total * (1 + bonus))
	data.coins += total
	data.stats.earned += total
	table.clear(data.backpack)
	track(player, "sell", total)
	onChanged(player)
	notify(player, ("Sold for %s Coins!"):format(total), Color3.fromRGB(255, 215, 0))
end

-- For the guide arrow: one ripe tile, one empty tile, and the plant that
-- will be ready soonest (positions, or nil).
function PlotService.guideTiles(player)
	local plot = plotOf[player]
	local data = DataService.get(player)
	local result = {}
	if not plot or not data then
		return result
	end
	local now = os.time()
	local soonest = math.huge
	for _, entry in plot.tiles do
		local tileData = data.tiles[tostring(entry.index)]
		if entry.index > data.soil and not tileData then
			if entry.index == data.soil + 1 then
				result.buy = entry.part.Position
				result.buyCost = GameConfig.SoilCosts[entry.index]
			end
		elseif not tileData then
			result.empty = result.empty or entry.part.Position
		else
			local info = Seeds.get(tileData.seed)
			local left = tileData.plantedAt + (tileData.growTime or (info and info.growTime) or 0) - now
			if left <= 0 then
				result.ripe = result.ripe or entry.part.Position
			elseif left < soonest then
				soonest = left
				result.growing = entry.part.Position
			end
		end
	end
	return result
end

-- Instant Grow: every planted crop becomes ready to harvest.
function PlotService.finishAll(player)
	local plot = plotOf[player]
	local data = DataService.get(player)
	if not plot or not data then
		return 0
	end
	local now = os.time()
	local count = 0
	for _, tileData in data.tiles do
		local info = Seeds.get(tileData.seed)
		local growTime = tileData.growTime or (info and info.growTime) or 0
		if now - tileData.plantedAt < growTime then
			tileData.plantedAt = now - growTime
			count += 1
		end
	end
	PlotService.refreshPlot(plot)
	onChanged(player)
	return count
end

function PlotService.allPlots()
	return plots
end

function PlotService.getPlot(player)
	return plotOf[player]
end

-- Planted tiles on a player's plot: { index, position, rarity }.
function PlotService.plantedTiles(player)
	local plot = plotOf[player]
	local data = DataService.get(player)
	local list = {}
	if plot and data then
		for _, entry in plot.tiles do
			local tileData = data.tiles[tostring(entry.index)]
			if tileData then
				local info = Seeds.get(tileData.seed)
				table.insert(list, { index = entry.index, position = entry.part.Position, rarity = info and info.rarity or "Common" })
			end
		end
	end
	return list
end

-- A bug finished eating a plant. Returns the seed name, or nil.
function PlotService.eatTile(player, index)
	local plot = plotOf[player]
	local data = DataService.get(player)
	local tileData = data and data.tiles[tostring(index)]
	if not plot or not tileData then
		return nil
	end
	data.tiles[tostring(index)] = nil
	clearVisual(plot.tiles[index])
	onChanged(player)
	return tileData.seed
end

function PlotService.assign(player)
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plotOf[player] = plot
			-- Saves from before soil was sold keep every tile they had planted.
			local data = DataService.get(player)
			if data then
				data.soil = math.clamp(data.soil or GameConfig.StartingSoil, 1, #plot.tiles)
				for key in data.tiles do
					data.soil = math.max(data.soil, math.min(tonumber(key) or 0, #plot.tiles))
				end
			end
			plot.sign.Text.Text = player.DisplayName .. "'s Garden"
			-- The owner's giant face floats over their garden, visible map-wide.
			local face = Instance.new("BillboardGui")
			face.Name = "OwnerFace"
			face.Size = UDim2.fromScale(16, 16)
			face.StudsOffset = Vector3.new(0, 24, 0)
			face.MaxDistance = 600
			local image = Instance.new("ImageLabel")
			image.Size = UDim2.fromScale(1, 1)
			image.BackgroundColor3 = Color3.fromRGB(255, 240, 190)
			image.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=420&h=420"):format(player.UserId)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = image
			local ring = Instance.new("UIStroke")
			ring.Thickness = 6
			ring.Color = Color3.fromRGB(255, 215, 0)
			ring.Parent = image
			image.Parent = face
			face.Parent = plot.model.Base
			PlotService.refreshPlot(plot)
			return plot
		end
	end
	return nil
end

-- The floating face badge turns red (and pulses) while the garden is attacked.
local GOLD, RED = Color3.fromRGB(255, 215, 0), Color3.fromRGB(255, 30, 30)
function PlotService.setAttacked(player, attacked)
	local plot = plotOf[player]
	local face = plot and plot.model.Base:FindFirstChild("OwnerFace")
	local ring = face and face:FindFirstChildWhichIsA("UIStroke", true)
	if not ring then
		return
	end
	local pulse = ring:FindFirstChild("Pulse")
	if pulse then
		pulse:Destroy()
	end
	ring.Color = attacked and RED or GOLD
	ring.Thickness = attacked and 10 or 6
	ring.Transparency = 0
	if attacked then
		-- A marker object keeps the tween findable so it can be stopped later.
		local marker = Instance.new("BoolValue")
		marker.Name = "Pulse"
		marker.Parent = ring
		local tween = TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 18 })
		tween:Play()
		marker.Destroying:Connect(function()
			tween:Cancel()
		end)
	end
end

function PlotService.release(player)
	local plot = plotOf[player]
	if not plot then
		return
	end
	plot.owner = nil
	plotOf[player] = nil
	plot.sign.Text.Text = "Empty plot"
	local face = plot.model.Base:FindFirstChild("OwnerFace")
	if face then
		face:Destroy()
	end
	for _, entry in plot.tiles do
		clearVisual(entry)
		applyLock(entry, #plot.tiles) -- unowned gardens show plain soil
	end
end

function PlotService.teleportHome(player)
	local plot = plotOf[player]
	local character = player.Character
	if plot and character then
		character:PivotTo(CFrame.new(plot.model.Base.Position + Vector3.new(0, 5, plot.model.Base.Size.Z / 2 + 4)))
	end
end

function PlotService.start(deps, plotsFolder)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	track = deps.track

	local radius = 75
	for i = 1, GameConfig.PlotCount do
		local angle = (i - 1) / GameConfig.PlotCount * math.pi * 2
		local center = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		table.insert(plots, buildPlot(i, center, plotsFolder))
	end

	task.spawn(function()
		while true do
			task.wait(1)
			for _, plot in plots do
				if plot.owner then
					PlotService.refreshPlot(plot)
				end
			end
		end
	end)
end

return PlotService
