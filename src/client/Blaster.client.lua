-- Weapons on screen: a hotbar to pick one (or empty hands), and a red
-- crosshair that locks onto the nearest attacker in range. The weapon in
-- hand fires at that one by itself.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StateChanged = Remotes:WaitForChild("StateChanged")
local SelectWeapon = Remotes:WaitForChild("SelectWeapon")

local weapon = "water"
local confettiOwned = false
local range = 24

local gui = Instance.new("ScreenGui")
gui.Name = "BlasterHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

-- Weapon hotbar ------------------------------------------------------------
-- Round buttons down the right edge: empty hands, water blaster, confetti
-- (once owned), snowballs. The one in use has a gold ring.
local SLOTS = {
	{ id = "none", icon = "✋", color = Color3.fromRGB(95, 95, 105) },
	{ id = "water", icon = "🔫", color = Color3.fromRGB(60, 160, 255) },
	{ id = "confetti", icon = "🎉", color = Color3.fromRGB(235, 90, 160) },
	{ id = "snow", icon = "❄️", color = Color3.fromRGB(150, 215, 255) },
}
local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(1, 0.5)
bar.Position = UDim2.new(1, -12, 0.5, -30)
bar.Size = UDim2.fromOffset(58, 260)
bar.BackgroundTransparency = 1
bar:SetAttribute("SideMenu", true)
bar.Parent = gui
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Parent = bar
local scale = Instance.new("UIScale")
scale.Parent = bar
local function fit()
	local camera = workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(camera.ViewportSize.Y / 620, 0.6, 1.1)
	end
end
fit()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

local buttons = {}
local showBar
local lockedPlayer -- another player in the snowball crosshair, if any
local function throwSnowball()
	SelectWeapon:FireServer("throw", lockedPlayer and lockedPlayer.UserId or nil)
end
for order, slot in SLOTS do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(58, 58)
	b.LayoutOrder = order
	b.BackgroundColor3 = slot.color
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.Text = slot.icon
	b.Parent = bar
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = b
	buttons[slot.id] = { button = b, stroke = stroke }
	b.Activated:Connect(function()
		if weapon == slot.id then
			if slot.id == "snow" then
				throwSnowball() -- at the player in the crosshair, or straight ahead
			end
			return
		end
		weapon = slot.id -- shown at once; the server's answer follows
		showBar()
		SelectWeapon:FireServer(slot.id)
	end)
end

function showBar()
	for id, entry in buttons do
		local on = id == weapon
		entry.stroke.Color = on and Color3.fromRGB(255, 215, 0) or Color3.new(1, 1, 1)
		entry.stroke.Thickness = on and 5 or 3
		entry.button.BackgroundTransparency = on and 0 or 0.35
	end
	buttons.confetti.button.Visible = confettiOwned
end
showBar()

-- Crosshair ---------------------------------------------------------------
local cross = Instance.new("BillboardGui")
cross.Name = "Crosshair"
cross.Size = UDim2.fromOffset(84, 84)
cross.AlwaysOnTop = true
cross.Enabled = false
cross.Parent = gui
local ring = Instance.new("Frame")
ring.Size = UDim2.fromScale(0.72, 0.72)
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.BackgroundTransparency = 1
ring.Parent = cross
local ringCorner = Instance.new("UICorner")
ringCorner.CornerRadius = UDim.new(1, 0)
ringCorner.Parent = ring
local ringStroke = Instance.new("UIStroke")
ringStroke.Thickness = 4
ringStroke.Color = Color3.fromRGB(255, 40, 40)
ringStroke.Parent = ring
for _, tick in { { 0.5, 0.08, 6, 0.2 }, { 0.5, 0.92, 6, 0.2 }, { 0.08, 0.5, 0.2, 6 }, { 0.92, 0.5, 0.2, 6 } } do
	local t = Instance.new("Frame")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(tick[1], tick[2])
	-- A number above 1 is pixels (the thin side); below 1 is a share of the crosshair.
	t.Size = UDim2.new(tick[3] < 1 and tick[3] or 0, tick[3] >= 1 and tick[3] or 0, tick[4] < 1 and tick[4] or 0, tick[4] >= 1 and tick[4] or 0)
	t.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
	t.BorderSizePixel = 0
	t.Parent = cross
end
local dot = Instance.new("Frame")
dot.Size = UDim2.fromOffset(8, 8)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
dot.BorderSizePixel = 0
dot.Parent = cross
local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(1, 0)
dotCorner.Parent = dot
local pulse = Instance.new("UIScale")
pulse.Parent = ring
TweenService:Create(pulse, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 }):Play()

-- Tapping the crosshair throws a snowball at the player it is on.
local tap = Instance.new("TextButton")
tap.Size = UDim2.fromScale(1, 1)
tap.BackgroundTransparency = 1
tap.Text = ""
tap.Parent = cross
tap.Activated:Connect(function()
	if weapon == "snow" and lockedPlayer then
		throwSnowball()
	end
end)

local RED, ICE = Color3.fromRGB(255, 40, 40), Color3.fromRGB(120, 220, 255)
local function tint(color)
	ringStroke.Color = color
	for _, child in cross:GetChildren() do
		if child:IsA("Frame") and child ~= ring then
			child.BackgroundColor3 = color
		end
	end
end

-- With snowballs out and no attackers about: the nearest other player.
local function nearestPlayer()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil, nil
	end
	local best, bestPart, bestDistance = nil, nil, range
	for _, other in Players:GetPlayers() do
		local part = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if part then
			local d = (part.Position - root.Position).Magnitude
			if d <= bestDistance then
				best, bestPart, bestDistance = other, part, d
			end
		end
	end
	return best, bestPart
end

local function nearest()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local best, bestDistance = nil, range
	for _, part in CollectionService:GetTagged("Attacker") do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			local d = (part.Position - root.Position).Magnitude
			if d <= bestDistance then
				best, bestDistance = part, d
			end
		end
	end
	return best
end

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	local target = if weapon == "none" then nil else nearest()
	lockedPlayer = nil
	if not target and weapon == "snow" then
		lockedPlayer, target = nearestPlayer()
	end
	tint(lockedPlayer and ICE or RED) -- red on attackers, icy blue on players
	if cross.Adornee ~= target then
		cross.Adornee = target
		-- On the boss it sits higher, clear of the boss's HIT! button.
		cross.StudsOffsetWorldSpace = (target and target.Name == "Boss") and Vector3.new(0, 7, 0) or Vector3.zero
	end
	cross.Enabled = target ~= nil
end)

StateChanged.OnClientEvent:Connect(function(state)
	local b = state and state.blaster
	if b then
		weapon = b.weapon or weapon
		confettiOwned = b.confettiOwned == true
		range = b.range or range
		showBar()
	end
end)
