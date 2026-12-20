-- Garden fences. Attackers on the ground have to chew through the fence
-- before they can reach the crops. The fence has health, can be repaired and
-- upgraded with Coins (Wood, Stone, Steel, Laser), and the Laser Fence zaps
-- whatever chews on it.
--
-- A broken fence never costs the player anything else: attackers simply walk
-- in, the same as before fences existed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bugs = require(ReplicatedStorage.Shared.Bugs)

local FenceService = {}

local DataService, onChanged, notify, PlotService
local fences = {} -- [Player] = { model, bar, fill, label, prompt, min, max }
local MARGIN = 2.5 -- studs between the garden's edge and the fence

local function coinText(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function state(data)
	data.fence = data.fence or { tier = 1, hp = Bugs.Fences[1].hp } -- everyone starts with a free Wood fence
	local tier = math.clamp(data.fence.tier or 1, 1, #Bugs.Fences)
	data.fence.tier = tier
	data.fence.hp = math.clamp(data.fence.hp or 0, 0, Bugs.Fences[tier].hp)
	return data.fence, Bugs.Fences[tier]
end

local function repairCost(fence, info)
	local missing = 1 - fence.hp / info.hp
	return math.max(1, math.ceil(info.repair * missing))
end

local function refreshLook(player)
	local built = fences[player]
	local data = DataService.get(player)
	if not built or not data then
		return
	end
	local fence, info = state(data)
	local broken = fence.hp <= 0
	for _, part in built.model:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "Post" then
			part.Color = info.color
			part.Material = info.laser and Enum.Material.Neon or info.material
			part.Transparency = broken and 0.85 or 0
		end
	end
	local fraction = fence.hp / info.hp
	built.fill.Size = UDim2.fromScale(fraction, 1)
	built.fill.BackgroundColor3 = fraction > 0.5 and Color3.fromRGB(90, 220, 110) or (fraction > 0.2 and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(240, 60, 60))
	built.label.Text = broken and (info.name .. " Fence BROKEN") or ("%s Fence  %d / %d"):format(info.name, math.ceil(fence.hp), info.hp)
	-- The bar only shows when the fence is hurt, so calm gardens stay tidy.
	built.bar.Enabled = fraction < 1
	local nextInfo = Bugs.Fences[fence.tier + 1]
	if fraction < 1 then
		built.prompt.ActionText = ("Fix fence (%s Coins)"):format(coinText(repairCost(fence, info)))
		built.prompt.Enabled = true
	elseif nextInfo then
		built.prompt.ActionText = ("%s Fence (%s Coins)"):format(nextInfo.name, coinText(nextInfo.cost))
		built.prompt.Enabled = true
	else
		built.prompt.Enabled = false
	end
	built.prompt.ObjectText = info.name .. " Fence"
end

local function onPrompt(player, owner)
	if player ~= owner then
		notify(player, "Only the owner can fix this fence.")
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	local fence, info = state(data)
	if fence.hp < info.hp then
		local cost = repairCost(fence, info)
		if data.coins < cost then
			notify(player, ("Fixing the fence costs %s Coins."):format(coinText(cost)), Color3.fromRGB(255, 120, 120))
			return
		end
		data.coins -= cost
		fence.hp = info.hp
		notify(player, "Fence fixed!", Color3.fromRGB(120, 255, 120))
	else
		local nextInfo = Bugs.Fences[fence.tier + 1]
		if not nextInfo then
			return
		end
		if data.coins < nextInfo.cost then
			notify(player, ("A %s Fence costs %s Coins."):format(nextInfo.name, coinText(nextInfo.cost)), Color3.fromRGB(255, 120, 120))
			return
		end
		data.coins -= nextInfo.cost
		fence.tier += 1
		fence.hp = nextInfo.hp
		notify(player, ("%s Fence built! %s"):format(nextInfo.name, nextInfo.laser and "It zaps anything that chews on it." or "It is much tougher."), Color3.fromRGB(120, 255, 120), true)
	end
	refreshLook(player)
	onChanged(player)
end

local function piece(model, name, size, position)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false -- players and pets walk straight through
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Position = position
	part.Parent = model
	return part
end

function FenceService.addPlayer(player)
	FenceService.removePlayer(player)
	local plot = PlotService.getPlot(player)
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local base = plot.model.Base
	local half = Vector3.new(base.Size.X / 2 + MARGIN, 0, base.Size.Z / 2 + MARGIN)
	local centre = base.Position
	local model = Instance.new("Model")
	model.Name = "Fence"

	for _, y in { 1.6, 3 } do
		piece(model, "Rail", Vector3.new(half.X * 2, 0.5, 0.4), centre + Vector3.new(0, y, -half.Z))
		piece(model, "Rail", Vector3.new(half.X * 2, 0.5, 0.4), centre + Vector3.new(0, y, half.Z))
		piece(model, "Rail", Vector3.new(0.4, 0.5, half.Z * 2), centre + Vector3.new(-half.X, y, 0))
		piece(model, "Rail", Vector3.new(0.4, 0.5, half.Z * 2), centre + Vector3.new(half.X, y, 0))
	end
	local posts = {}
	for _, sx in { -1, 0, 1 } do
		for _, sz in { -1, 0, 1 } do
			if sx ~= 0 or sz ~= 0 then
				local post = piece(model, "Post", Vector3.new(0.8, 4, 0.8), centre + Vector3.new(sx * half.X, 1.8, sz * half.Z))
				post.Color = Color3.fromRGB(95, 70, 50)
				post.Material = Enum.Material.Wood
				table.insert(posts, post)
			end
		end
	end

	-- Health bar and the fix/upgrade button live on a post at the front.
	local front = piece(model, "Post", Vector3.new(1, 5, 1), centre + Vector3.new(half.X * 0.55, 2.3, half.Z))
	front.Color = Color3.fromRGB(95, 70, 50)
	front.Material = Enum.Material.Wood
	local bar = Instance.new("BillboardGui")
	bar.Name = "FenceHealth"
	bar.Size = UDim2.fromScale(12, 2.4)
	bar.StudsOffset = Vector3.new(0, 5, 0)
	bar.MaxDistance = 140
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = bar
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 0.4)
	back.Position = UDim2.fromScale(0, 0.55)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BorderSizePixel = 0
	back.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = back
	bar.Parent = front

	local prompt = Instance.new("ProximityPrompt")
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = front
	prompt.Triggered:Connect(function(who)
		onPrompt(who, player)
	end)

	model.Parent = plot.model
	fences[player] = {
		model = model,
		bar = bar,
		fill = fill,
		label = label,
		prompt = prompt,
		centre = centre,
		half = half,
	}
	refreshLook(player)
end

-- The defense store's button: fixes the player's own fence if it is hurt,
-- otherwise builds the next fence up. Same as the post beside the garden.
function FenceService.upgrade(player)
	onPrompt(player, player)
end

function FenceService.view(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	local fence, info = state(data)
	local nextInfo = Bugs.Fences[fence.tier + 1]
	return {
		name = info.name,
		hurt = fence.hp < info.hp,
		repair = fence.hp < info.hp and repairCost(fence, info) or 0,
		nextName = nextInfo and nextInfo.name or nil,
		nextCost = nextInfo and nextInfo.cost or nil,
	}
end

function FenceService.removePlayer(player)
	local built = fences[player]
	if built then
		built.model:Destroy()
		fences[player] = nil
	end
end

-- Is a ground attacker at `position` standing against this player's fence?
-- True only when the fence still has health and the attacker is just outside it.
function FenceService.blocks(player, position)
	local built = fences[player]
	local data = built and DataService.get(player)
	if not data or state(data).hp <= 0 then
		return false
	end
	local dx = math.abs(position.X - built.centre.X) - built.half.X
	local dz = math.abs(position.Z - built.centre.Z) - built.half.Z
	local outside = math.max(dx, dz) -- how far outside the fence line (negative = inside)
	return outside >= 0 and outside < 2
end

-- An attacker chews for `dt` seconds. Returns the damage the fence deals
-- back to it (only the Laser Fence bites back).
function FenceService.chew(player, dt)
	local data = DataService.get(player)
	if not data then
		return 0
	end
	local fence, info = state(data)
	local before = fence.hp
	fence.hp = math.max(0, fence.hp - Bugs.FenceChew * dt)
	if math.ceil(before) ~= math.ceil(fence.hp) then
		refreshLook(player)
		if fence.hp <= 0 then
			notify(player, "Your fence broke! Fix it at the fence post after the attack.", Color3.fromRGB(255, 120, 90), true)
		end
	end
	return info.laser and info.laser * dt or 0
end

-- Upgrades a player's fence to at least `tier`, fully repaired (Defender Pack).
function FenceService.raiseTo(player, tier)
	local data = DataService.get(player)
	if not data then
		return
	end
	local fence = state(data)
	fence.tier = math.clamp(math.max(fence.tier, tier), 1, #Bugs.Fences)
	fence.hp = Bugs.Fences[fence.tier].hp
	refreshLook(player)
	onChanged(player)
end

function FenceService.start(deps, plotService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PlotService = plotService
	Players.PlayerRemoving:Connect(FenceService.removePlayer)
end

return FenceService
