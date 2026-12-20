-- Swarm UI: bug counter, Meteor Shower button, optional rewarded ad, and
-- the Starter Pack offer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local AdService = game:GetService("AdService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Products = require(Shared:WaitForChild("Products"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local state = nil
local adAvailable = false
local busy = false

local function make(class, props, children)
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	return inst
end
local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 12) })
end
local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	return make("TextLabel", props)
end
local function button(props, onClick)
	props.Font = Enum.Font.FredokaOne
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	local b = make("TextButton", props, { corner(10) })
	b.Activated:Connect(onClick)
	return b
end

local gui = make("ScreenGui", { Name = "SwarmHud", ResetOnSpawn = false })

-- Swarm panel (right side) ---------------------------------------------------
local panel = make("Frame", {
	Size = UDim2.fromOffset(250, 190),
	Position = UDim2.new(1, -260, 0.5, -95),
	BackgroundTransparency = 1,
	Parent = gui,
}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }) })

local bugLabel = text({ Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Text = "", TextColor3 = Color3.fromRGB(255, 110, 110), TextStrokeTransparency = 0.3, Parent = panel })

local meteorButton = button({ Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 2, BackgroundColor3 = Color3.fromRGB(235, 110, 30), Text = "", Parent = panel }, function()
	if busy or not state then
		return
	end
	local swarm = state.swarm
	if swarm.meteors > 0 then
		busy = true
		Remotes.UseMeteor:InvokeServer()
		busy = false
	elseif Products.MeteorShower.id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, Products.MeteorShower.id)
	end
end)

-- Optional: the label says exactly what you get and what you do.
local adButton = button({ Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 3, BackgroundColor3 = Color3.fromRGB(70, 120, 200), Text = "Watch an ad: get 1 Meteor Shower", Visible = false, Parent = panel }, function()
	if busy then
		return
	end
	busy = true
	Remotes.WatchAd:InvokeServer()
	busy = false
end)

local pulse = TweenService:Create(meteorButton, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundColor3 = Color3.fromRGB(255, 200, 60) })

local function checkAd()
	if Products.MeteorShower.id == 0 then
		adAvailable = false
		return
	end
	local ok, result = pcall(function()
		return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
	end)
	adAvailable = ok and result ~= nil and result.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
end

-- Starter Pack -------------------------------------------------------------
local pack = Products.StarterPackContents
local offer = make("Frame", {
	Size = UDim2.fromOffset(380, 380),
	Position = UDim2.new(0.5, -190, 0.5, -190),
	BackgroundColor3 = Color3.fromRGB(50, 70, 40),
	Visible = false,
	ZIndex = 6,
	Parent = gui,
}, { corner(18), make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(255, 215, 0) }) })
text({ Size = UDim2.new(1, -32, 0, 44), Position = UDim2.fromOffset(16, 10), Text = "Starter Pack", TextColor3 = Color3.fromRGB(255, 215, 0), ZIndex = 6, Parent = offer })
text({ Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 56), Text = "Everything inside (nothing random):", TextColor3 = Color3.fromRGB(220, 235, 210), ZIndex = 6, Parent = offer })
for i, line in pack.lines do
	text({ Size = UDim2.new(1, -48, 0, 28), Position = UDim2.fromOffset(24, 56 + i * 32), Text = line, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = offer })
end
button({ Size = UDim2.new(1, -32, 0, 56), Position = UDim2.new(0, 16, 1, -124), BackgroundColor3 = Color3.fromRGB(80, 180, 80), Text = ("Get it for %d Robux"):format(Products.StarterPack.price), ZIndex = 6, Parent = offer }, function()
	offer.Visible = false
	MarketplaceService:PromptProductPurchase(player, Products.StarterPack.id)
end)
button({ Size = UDim2.new(1, -32, 0, 44), Position = UDim2.new(0, 16, 1, -58), BackgroundColor3 = Color3.fromRGB(90, 90, 90), Text = "No thanks", ZIndex = 6, Parent = offer }, function()
	offer.Visible = false
end)

local starterButton = button({
	Size = UDim2.fromOffset(110, 44),
	Position = UDim2.new(0, 10, 0.5, 134),
	BackgroundColor3 = Color3.fromRGB(80, 160, 220),
	Text = "Starter Pack",
	Visible = false,
	Parent = gui,
}, function()
	offer.Visible = not offer.Visible
end)

Remotes.OfferStarter.OnClientEvent:Connect(function()
	offer.Visible = true
end)

-- Render -------------------------------------------------------------------
local function render()
	if not state or not state.swarm then
		return
	end
	local swarm = state.swarm
	bugLabel.Visible = swarm.active
	bugLabel.Text = ("%s in your garden: %d"):format(swarm.label or "Bugs", swarm.bugs)

	local canBuy = Products.MeteorShower.id ~= 0
	meteorButton.Visible = swarm.meteors > 0 or (swarm.active and canBuy)
	if swarm.meteors > 0 then
		meteorButton.Text = (swarm.tutorial and "FREE Meteor Shower" or "Meteor Shower") .. (" x%d"):format(swarm.meteors)
	else
		meteorButton.Text = ("Buy Meteor Shower (%d Robux)"):format(Products.MeteorShower.price)
	end
	if swarm.active and swarm.meteors > 0 then
		pulse:Play()
	else
		pulse:Cancel()
		meteorButton.BackgroundColor3 = Color3.fromRGB(235, 110, 30)
	end
	adButton.Visible = swarm.active and not swarm.tutorial and swarm.meteors == 0 and adAvailable

	local store = state.store
	starterButton.Visible = store ~= nil and store.starterId ~= 0 and not store.starterBought
	if store and store.starterBought then
		offer.Visible = false
	end
end

local wasActive = false
Remotes.StateChanged.OnClientEvent:Connect(function(newState)
	state = newState
	local active = state.swarm and state.swarm.active
	if active and not wasActive then
		task.spawn(function()
			checkAd()
			render()
		end)
	end
	wasActive = active
	render()
end)

-- Shrink the whole HUD on small screens (phones).
do
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local function fit()
		local camera = workspace.CurrentCamera
		if camera then
			uiScale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.45, 1)
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
end

gui.Parent = player:WaitForChild("PlayerGui")
