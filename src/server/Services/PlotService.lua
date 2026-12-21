-- Garden plots: assigns one plot per player, handles planting, growing
-- (including offline growth, since timers use os.time()) and harvesting.

local Players = game:GetService("Players")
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
	local sign = World.label(base, "Empty plot", Color3.new(1, 1, 1), 9, 20, 3, 40)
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
		local gui = World.label(plant.Root, "", Color3.new(1, 1, 1), 3, 5, 1, 20)
		gui.Name = "Timer"
		plant.Parent = entry.part
		plant:PivotTo(CFrame.new(entry.part.Position + Vector3.new(0, entry.part.Size.Y / 2, 0)))
	end
	-- Grows from a sprout to full size. Only rescale when it visibly changed.
	local scale = math.floor((0.25 + progress * 0.75) * 40 + 0.5) / 40
	if tileData.mutations and table.find(tileData.mutations, "Giant") then
		scale = 5
	end
	if plant:GetAttribute("Scale") ~= scale then
		plant:SetAttribute("Scale", scale)
		plant:ScaleTo(scale)
		plant.Root.Timer.StudsOffset = Vector3.new(0, 1.5 + 6.5 * scale, 0)
	end

	local timer = plant.Root.Timer.Text
	-- Mutations are rolled the moment the crop is ripe, so they show in the
	-- garden: a coloured glow, and Giant crops swell to the size of a house.
	if progress >= 1 and not tileData.mutations and tileData.first then
		tileData.mutations = { GameConfig.FirstCropMutation }
	end
	if progress >= 1 and not tileData.mutations and entry.owner then
		local luck = table.clone(PlotService.getBoosts(entry.owner).luck)
		for name, mult in PlotService.weatherBoost() or {} do
			luck[name] = (luck[name] or 1) * mult
		end
		tileData.mutations = (Mutations.roll(rng, GameConfig.isSwarmWeekend(os.time()), luck, PlotService.isNight ~= nil and PlotService.isNight()))
		if table.find(tileData.mutations, "Giant") then
			announce(("A GIANT %s is growing in %s's garden!"):format(tileData.seed, entry.owner.DisplayName), Mutations.ByName.Giant.color)
		end
	end
	local mutated = tileData.mutations and #tileData.mutations > 0
	if mutated and not plant.Root:FindFirstChild("Mutation") then
		local best = Mutations.ByName[tileData.mutations[#tileData.mutations]]
		for _, name in tileData.mutations do
			if Mutations.ByName[name].multiplier > best.multiplier then
				best = Mutations.ByName[name]
			end
		end
		local glow = Instance.new("PointLight")
		glow.Name = "Mutation"
		glow.Color = best.color
		glow.Brightness = 2.5
		glow.Range = 12
		glow.Parent = plant.Root
		local shimmer = Instance.new("ParticleEmitter")
		shimmer.Color = ColorSequence.new(best.color)
		shimmer.LightEmission = 1
		shimmer.Rate = 14
		shimmer.Lifetime = NumberRange.new(0.8, 1.4)
		shimmer.Speed = NumberRange.new(1, 3)
		shimmer.SpreadAngle = Vector2.new(180, 180)
		shimmer.Size = NumberSequence.new(0.5, 0)
		shimmer.Parent = plant.Root
		local highlight = Instance.new("Highlight")
		highlight.FillColor = best.color
		highlight.FillTransparency = 0.45
		highlight.OutlineColor = best.color
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = plant
		if table.find(tileData.mutations, "Giant") then
			plant:SetAttribute("Scale", 5)
			plant:ScaleTo(5)
			plant.Root.Timer.StudsOffset = Vector3.new(0, 34, 0)
		end
	end
	if progress >= 1 then
		if entry.prompt.ActionText ~= "Harvest" and entry.owner then
			onChanged(entry.owner)
		end
		timer.Text = (mutated and (table.concat(tileData.mutations, " ") .. " ") or "") .. tileData.seed .. "  Ready!"
		timer.TextColor3 = mutated and Mutations.ByName[tileData.mutations[1]].color or Color3.fromRGB(120, 255, 120)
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

-- A brand new player who has not picked their first crop yet.
local function isFirstCrop(data)
	return data.stats.harvested == 0 and not data.tutorialDone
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
	local first = isFirstCrop(data)
	if first then
		growTime = math.min(growTime, GameConfig.FirstCropSeconds)
	end
	data.tiles[tostring(entry.index)] = { seed = seedName, plantedAt = os.time(), growTime = growTime, first = first or nil }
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
	-- Normally rolled already, when the crop ripened (see updateVisual).
	local mutations = tileData.mutations
	if not mutations then
		local luck = table.clone(PlotService.getBoosts(player).luck)
		for name, mult in PlotService.weatherBoost() or {} do
			luck[name] = (luck[name] or 1) * mult
		end
		mutations = (Mutations.roll(rng, GameConfig.isSwarmWeekend(os.time()), luck, PlotService.isNight ~= nil and PlotService.isNight()))
	end
	local multiplier = Mutations.multiplier(mutations)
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
	-- Pet Abilities like Coin Sniffer raise the sale price. So do Prestige levels.
	local bonus = PlotService.getBoosts(player).sell or 0
	local prestige = (data.prestige or 0) * GameConfig.PrestigeCoinBonus
	total = math.floor(total * (1 + bonus) * (1 + prestige))
	data.coins += total
	data.stats.earned += total
	table.clear(data.backpack)
	track(player, "sell", total)
	onChanged(player)
	local extras = {}
	if prestige > 0 then
		table.insert(extras, ("+%d%% Prestige"):format(prestige * 100))
	end
	notify(player, ("Sold for %s Coins!%s"):format(total, #extras > 0 and ("  (" .. table.concat(extras, ", ") .. ")") or ""), Color3.fromRGB(255, 215, 0))
end

-- Friends -------------------------------------------------------------------
-- Who is friends with whom, for teams. Looked up once per pair of players
-- (it is a web call) and remembered. Friends give no Coin bonus, so solo
-- players are never at a disadvantage.
local friendsOf = {} -- [Player] = { [Player] = true }
local rebuildTeams -- defined below, under Teams

local function refreshFriends(player)
	friendsOf[player] = friendsOf[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, isFriend = pcall(function()
					return player:IsFriendsWith(other.UserId)
				end)
				if ok and isFriend and player.Parent and other.Parent then
					local first = not friendsOf[player][other]
					friendsOf[player][other] = true
					friendsOf[other] = friendsOf[other] or {}
					friendsOf[other][player] = true
					rebuildTeams()
					if first then
						local text = "You and %s are on a team! Your pets guard each other's gardens."
						notify(player, text:format(other.DisplayName), Color3.fromRGB(120, 255, 160))
						notify(other, text:format(player.DisplayName), Color3.fromRGB(120, 255, 160))
					end
				end
			end)
		end
	end
end

-- Teams ----------------------------------------------------------------------
-- Roblox friends on the same server are put on a team together by
-- themselves (an invited friend is a friend, so invites team up too). A team
-- shows as a coloured group in Roblox's player list and as a coloured banner
-- on each member's giant face badge. Perks can hang off player.Team later.
local Teams = game:GetService("Teams")
local TEAM_COLORS = { "Bright blue", "Bright red", "Bright green", "Bright violet", "Bright orange", "Hot pink" }

local function teamBanner(player)
	local plot = plotOf[player]
	local face = plot and plot.model.Base:FindFirstChild("OwnerFace")
	if not face then
		return
	end
	local banner = face:FindFirstChild("Team")
	local team = player.Team
	if not team then
		if banner then
			banner:Destroy()
		end
		return
	end
	if not banner then
		banner = Instance.new("TextLabel")
		banner.Name = "Team"
		banner.Size = UDim2.fromScale(1.1, 0.2)
		banner.Position = UDim2.fromScale(-0.05, -0.26)
		banner.Font = Enum.Font.FredokaOne
		banner.TextScaled = true
		banner.TextColor3 = Color3.new(1, 1, 1)
		banner.TextStrokeTransparency = 0
		banner.ZIndex = 4
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.4, 0)
		round.Parent = banner
		banner.Parent = face
	end
	banner.BackgroundColor3 = team.TeamColor.Color
	banner.Text = team.Name
end

function rebuildTeams()
	local players = Players:GetPlayers()
	local seen = {}
	local used = {}
	for _, start in players do
		if seen[start] then
			continue
		end
		-- Everyone linked to `start` through friends (friends of friends count).
		local group, queue = {}, { start }
		seen[start] = true
		while #queue > 0 do
			local current = table.remove(queue)
			table.insert(group, current)
			for other in friendsOf[current] or {} do
				if other.Parent and not seen[other] then
					seen[other] = true
					table.insert(queue, other)
				end
			end
		end
		if #group < 2 then
			start.Team = nil
			start.Neutral = true
			continue
		end
		table.sort(group, function(a, b)
			return a.UserId < b.UserId
		end)
		local name = "Team " .. group[1].DisplayName
		local team = Teams:FindFirstChild(name)
		if not team then
			team = Instance.new("Team")
			team.Name = name
			team.AutoAssignable = false
			local plot = plotOf[group[1]]
			local index = plot and table.find(plots, plot) or 1
			team.TeamColor = BrickColor.new(TEAM_COLORS[(index - 1) % #TEAM_COLORS + 1])
			team.Parent = Teams
		end
		used[team] = true
		for _, member in group do
			member.Neutral = false
			member.Team = team
		end
	end
	for _, team in Teams:GetChildren() do
		if team:IsA("Team") and not used[team] then
			team:Destroy()
		end
	end
	for _, player in players do
		pcall(teamBanner, player)
	end
end

local function forgetFriends(player)
	friendsOf[player] = nil
	for _, list in friendsOf do
		list[player] = nil
	end
	task.defer(rebuildTeams)
end

-- Prestige --------------------------------------------------------------------
-- An emblem on the corner of the giant face badge: a coloured diamond with
-- the Prestige level on it. Original art, built from plain UI shapes.
local function updateEmblem(player)
	local plot = plotOf[player]
	local data = DataService.get(player)
	local face = plot and plot.model.Base:FindFirstChild("OwnerFace")
	if not face or not data then
		return
	end
	local old = face:FindFirstChild("Prestige")
	if old then
		old:Destroy()
	end
	local level = data.prestige or 0
	if level < 1 then
		return
	end
	local color = GameConfig.PrestigeColors[math.min(level, #GameConfig.PrestigeColors)]
	local holder = Instance.new("Frame")
	holder.Name = "Prestige"
	holder.Size = UDim2.fromScale(0.42, 0.42)
	holder.Position = UDim2.fromScale(0.66, 0.66)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 3
	local wings = Instance.new("Frame") -- a wide bar behind the diamond, like wings
	wings.Size = UDim2.fromScale(1.25, 0.26)
	wings.AnchorPoint = Vector2.new(0.5, 0.5)
	wings.Position = UDim2.fromScale(0.5, 0.5)
	wings.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.35)
	wings.BorderSizePixel = 0
	wings.ZIndex = 3
	local wingRound = Instance.new("UICorner")
	wingRound.CornerRadius = UDim.new(0.5, 0)
	wingRound.Parent = wings
	wings.Parent = holder
	local diamond = Instance.new("Frame")
	diamond.Size = UDim2.fromScale(0.7, 0.7)
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = color
	diamond.BorderSizePixel = 0
	diamond.ZIndex = 4
	local edge = Instance.new("UIStroke")
	edge.Thickness = 4
	edge.Color = Color3.new(1, 1, 1)
	edge.Parent = diamond
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
	shine.Rotation = 45
	shine.Parent = diamond
	diamond.Parent = holder
	local number = Instance.new("TextLabel")
	number.Size = UDim2.fromScale(0.6, 0.6)
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.fromScale(0.5, 0.5)
	number.BackgroundTransparency = 1
	number.Font = Enum.Font.FredokaOne
	number.TextScaled = true
	number.TextColor3 = Color3.new(1, 1, 1)
	number.TextStrokeTransparency = 0
	number.Text = tostring(level)
	number.ZIndex = 5
	number.Parent = holder
	holder.Parent = face
	plot.sign.Text.Text = ("%s's Garden\nPrestige %d (%s)"):format(player.DisplayName, level, GameConfig.PrestigeNames[math.min(level, #GameConfig.PrestigeNames)])
end

-- The player's level, in a blue circle on the other corner of the face badge.
local function updateLevelBadge(player)
	local plot = plotOf[player]
	local data = DataService.get(player)
	local face = plot and plot.model.Base:FindFirstChild("OwnerFace")
	if not face or not data then
		return
	end
	local badge = face:FindFirstChild("Level")
	if not badge then
		badge = Instance.new("TextLabel")
		badge.Name = "Level"
		badge.Size = UDim2.fromScale(0.36, 0.36)
		badge.Position = UDim2.fromScale(-0.04, 0.68)
		badge.BackgroundColor3 = Color3.fromRGB(40, 120, 230)
		badge.Font = Enum.Font.FredokaOne
		badge.TextScaled = true
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.TextStrokeTransparency = 0
		badge.ZIndex = 4
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = badge
		local edge = Instance.new("UIStroke")
		edge.Thickness = 4
		edge.Color = Color3.new(1, 1, 1)
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Parent = badge
		badge.Parent = face
	end
	badge.Text = tostring(data.level or 1)
end

function PlotService.refreshBadge(player)
	updateLevelBadge(player)
end

local prestigeAsked = {}
function PlotService.prestige(player)
	local plot = plotOf[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local level = data.prestige or 0
	if level >= GameConfig.PrestigeMax then
		notify(player, "You are at the top Prestige. Amazing!", Color3.fromRGB(255, 215, 0))
		return
	end
	if (data.soil or 1) < #plot.tiles then
		notify(player, ("Unlock all %d soil tiles to Prestige. You have %d."):format(#plot.tiles, data.soil or 1), Color3.fromRGB(255, 200, 120), true)
		return
	end
	-- Ask twice, because Prestige resets Coins and soil.
	if os.clock() - (prestigeAsked[player] or -100) > 12 then
		prestigeAsked[player] = os.clock()
		notify(player, ("PRESTIGE %d? Your Coins and soil start over. You KEEP pets and seeds, and earn +%d%% Coins forever. Tap again to confirm."):format(level + 1, GameConfig.PrestigeCoinBonus * 100), Color3.fromRGB(255, 215, 0), true)
		return
	end
	prestigeAsked[player] = nil
	data.prestige = level + 1
	data.coins = GameConfig.StartingCoins
	data.soil = GameConfig.StartingSoil
	for key in data.tiles do
		if (tonumber(key) or 0) > data.soil then
			data.tiles[key] = nil
		end
	end
	if not next(data.seeds) then
		data.seeds = table.clone(GameConfig.StartingSeeds) -- never start over with nothing to plant
	end
	PlotService.refreshPlot(plot)
	updateEmblem(player)
	onChanged(player)
	local name = GameConfig.PrestigeNames[math.min(level + 1, #GameConfig.PrestigeNames)]
	announce(("%s reached PRESTIGE %d (%s)!"):format(player.DisplayName, level + 1, name), GameConfig.PrestigeColors[math.min(level + 1, #GameConfig.PrestigeColors)])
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
				result.first = tileData.first
			elseif left < soonest then
				soonest = left
				result.growing = entry.part.Position
				result.first = tileData.first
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
	if tileData.mutations and table.find(tileData.mutations, "Giant") then
		return nil -- attackers cannot eat a Giant crop
	end
	data.tiles[tostring(index)] = nil
	clearVisual(plot.tiles[index])
	onChanged(player)
	return tileData.seed
end

-- Friends already on the server who have a free garden right beside theirs.
-- Returns { { userId, name, plot = index of that free garden } }. Yields.
function PlotService.startOptions(player)
	local options = {}
	local taken = {}
	for index, plot in plots do
		local owner = plot.owner
		if owner and owner ~= player then
			local ok, isFriend = pcall(function()
				return player:IsFriendsWith(owner.UserId)
			end)
			if ok and isFriend then
				for _, step in { 1, -1 } do
					local beside = (index - 1 + step) % #plots + 1
					if not plots[beside].owner and not taken[beside] then
						taken[beside] = true -- two friends never offer the same garden
						table.insert(options, { userId = owner.UserId, name = owner.DisplayName, plot = beside })
						break
					end
				end
			end
		end
	end
	return options
end

-- `wanted` is the garden number the player asked for; if it is gone they get
-- the first free one.
function PlotService.assign(player, wanted)
	local order = {}
	if wanted and plots[wanted] then
		table.insert(order, plots[wanted])
	end
	for _, plot in plots do
		table.insert(order, plot)
	end
	for _, plot in order do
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
			updateEmblem(player)
			updateLevelBadge(player)
			refreshFriends(player)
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
	forgetFriends(player)
	prestigeAsked[player] = nil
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
		local data = DataService.get(player)
		if data and isFirstCrop(data) then
			-- Beside the first soil tile and facing it, close enough to tap Plant.
			character:PivotTo(CFrame.new(plot.tiles[1].part.Position + Vector3.new(0, 4, 5.5)))
			return
		end
		character:PivotTo(CFrame.new(plot.model.Base.Position + Vector3.new(0, 5, plot.model.Base.Size.Z / 2 + 4)))
	end
end

function PlotService.start(deps, plotsFolder)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	track = deps.track

	-- Prestige statue, in the plaza between the pet vendors.
	local pedestal = World.part({ Name = "PrestigeStatue", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 5, 5), CFrame = CFrame.new(0, 1.7, -6) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(90, 90, 105), Material = Enum.Material.Marble })
	pedestal.Parent = workspace
	local gem = World.part({ Name = "Gem", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = CFrame.new(0, 5.4, -6) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.Neon, CanCollide = false })
	gem.Parent = pedestal
	World.label(gem, "PRESTIGE", Color3.fromRGB(255, 215, 0), 3, 10, 2.2, 30)
	local prestigePrompt = Instance.new("ProximityPrompt")
	prestigePrompt.ActionText = "Prestige"
	prestigePrompt.ObjectText = "Start over, earn more"
	prestigePrompt.HoldDuration = 0.5
	prestigePrompt.MaxActivationDistance = 12
	prestigePrompt.RequiresLineOfSight = false
	prestigePrompt.Parent = gem
	prestigePrompt.Triggered:Connect(function(player)
		PlotService.prestige(player)
	end)
	task.spawn(function()
		while true do
			gem.CFrame = gem.CFrame * CFrame.Angles(0, math.rad(3), 0)
			task.wait(0.05)
		end
	end)

	local radius = GameConfig.PlotRadius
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
