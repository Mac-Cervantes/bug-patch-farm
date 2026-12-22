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
-- Dark outline colour shared by buttons, windows and big text.
local OUTLINE = Color3.fromRGB(24, 20, 34)
-- Outline bright text so it reads over the 3D world. Tiny or dark text is left alone.
local function textOutline(label)
	local c = label.TextColor3
	if c.R * 0.3 + c.G * 0.59 + c.B * 0.11 < 0.45 then
		return
	end
	local h = label.Size.Y.Offset
	if h > 0 and h < 16 then
		return
	end
	make("UIStroke", { Name = "TextStroke", Thickness = (h <= 0 or h < 30) and 1.5 or 2, Color = OUTLINE, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
end
local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	local label = make("TextLabel", props)
	textOutline(label)
	return label
end

-- Style kit: one look for every menu (the same block is in each HUD script).
-- Top-lighter gradient for backgrounds and buttons.
local function gradient(dark)
	dark = dark or 0.72
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(dark, dark, dark)) })
end
-- Thick outline around a frame or button.
local function outline(thickness, color)
	return make("UIStroke", { Thickness = thickness or 2.5, Color = color or OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
-- Re-anchor to the middle (same place on screen) so scale animations grow
-- from the centre. Skipped inside list layouts, which place things themselves.
local function centre(obj)
	if obj.AnchorPoint ~= Vector2.new(0, 0) then
		return
	end
	local parent = obj.Parent
	if parent and parent:FindFirstChildOfClass("UIListLayout") then
		return
	end
	local s, p = obj.Size, obj.Position
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	obj.Position = UDim2.new(p.X.Scale + s.X.Scale / 2, p.X.Offset + math.floor(s.X.Offset / 2), p.Y.Scale + s.Y.Scale / 2, p.Y.Offset + math.floor(s.Y.Offset / 2))
end
-- Squish a little while pressed, bounce back on release. Never blocks input.
local PRESS_DOWN = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PRESS_UP = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local function press(b, amount)
	local scale = make("UIScale", { Name = "PressScale", Parent = b })
	local function up()
		TweenService:Create(scale, PRESS_UP, { Scale = 1 }):Play()
	end
	b.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		TweenService:Create(scale, PRESS_DOWN, { Scale = amount or 0.92 }):Play()
		-- A finger that slides off the button still lets it bounce back.
		local conn
		conn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				conn:Disconnect()
				up()
			end
		end)
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			up()
		end
	end)
	b.MouseLeave:Connect(up)
end
-- Gradient, dark outline, outlined text, padding and the press animation.
-- A button whose text is "X" becomes the round red close button.
local function styleButton(b)
	local isClose = b.Text == "X"
	local c = b:FindFirstChildOfClass("UICorner") or corner(10)
	c.Parent = b
	if isClose then
		c.CornerRadius = UDim.new(1, 0)
		b.BackgroundColor3 = Color3.fromRGB(235, 65, 65)
	end
	gradient().Parent = b
	if not b:FindFirstChildOfClass("UIStroke") then
		outline(2.5, isClose and Color3.new(1, 1, 1) or OUTLINE).Parent = b
	end
	make("UIStroke", { Name = "TextStroke", Thickness = 1.5, Color = OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = b })
	local big = b.Size.Y.Offset >= 40 and (b.Size.X.Scale > 0 or b.Size.X.Offset >= 100)
	local px, py = big and 8 or 4, big and 4 or 3
	if isClose then
		px, py = 6, 5
	end
	make("UIPadding", { PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px), PaddingTop = UDim.new(0, py), PaddingBottom = UDim.new(0, py), Parent = b })
	centre(b)
	press(b)
end
-- Window look: gradient, outline, coloured title bar, drop shadow, pop-in.
local POP = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local function window(frame, barColor, barHeight)
	centre(frame)
	gradient(0.62).Parent = frame
	if not frame:FindFirstChildOfClass("UIStroke") then
		outline(3).Parent = frame
	end
	make("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, -12, 0, barHeight or 44),
		Position = UDim2.fromOffset(6, 6),
		BackgroundColor3 = barColor,
		ZIndex = frame.ZIndex,
		Parent = frame,
	}, { corner(12), gradient(0.7) })
	local shadow = make("Frame", {
		Name = "Shadow",
		AnchorPoint = frame.AnchorPoint,
		Size = frame.Size,
		Position = frame.Position + UDim2.fromOffset(5, 8),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		ZIndex = frame.ZIndex - 1,
		Visible = frame.Visible,
		Parent = frame.Parent,
	}, { corner(18) })
	local scale = make("UIScale", { Name = "PopScale", Parent = frame })
	local shadowScale = make("UIScale", { Parent = shadow })
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		shadow.Visible = frame.Visible
		if frame.Visible then
			scale.Scale = 0.85
			shadowScale.Scale = 0.85
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
			TweenService:Create(shadowScale, POP, { Scale = 1 }):Play()
		end
	end)
end
-- A little breathing room so card outlines are not cut off by the scroll edge.
local function listPadding()
	return make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3) })
end
local function button(props, onClick)
	props.Font = Enum.Font.FredokaOne
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	local b = make("TextButton", props, { corner(10) })
	styleButton(b)
	b.Activated:Connect(onClick)
	return b
end

local gui = make("ScreenGui", { Name = "SwarmHud", ResetOnSpawn = false })

-- Swarm panel (right side) ---------------------------------------------------
local panel = make("Frame", {
	Size = UDim2.fromOffset(250, 190),
	Position = UDim2.new(1, -364, 0.5, -95), -- left of the round weapon buttons (Blaster.client.lua), on every screen size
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
window(offer, Color3.fromRGB(45, 125, 60), 50)
text({ Size = UDim2.new(1, -32, 0, 44), Position = UDim2.fromOffset(16, 9), Text = "Starter Pack", TextColor3 = Color3.fromRGB(255, 215, 0), ZIndex = 6, Parent = offer })
text({ Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 60), Text = "Everything inside (nothing random):", TextColor3 = Color3.fromRGB(220, 235, 210), ZIndex = 6, Parent = offer })
for i, line in pack.lines do
	text({ Size = UDim2.new(1, -48, 0, 28), Position = UDim2.fromOffset(24, 56 + i * 32), Text = line, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = offer })
end
button({ Size = UDim2.new(1, -32, 0, 56), Position = UDim2.new(0, 16, 1, -124), BackgroundColor3 = Color3.fromRGB(80, 180, 80), Text = ("Get it for %d Robux"):format(Products.StarterPack.price), ZIndex = 6, Parent = offer }, function()
	offer.Visible = false
	Products.prompt(MarketplaceService, player, Products.StarterPack)
end)
button({ Size = UDim2.new(1, -32, 0, 44), Position = UDim2.new(0, 16, 1, -58), BackgroundColor3 = Color3.fromRGB(90, 90, 90), Text = "No thanks", ZIndex = 6, Parent = offer }, function()
	offer.Visible = false
end)

local starterButton = button({
	Size = UDim2.fromOffset(150, 44),
	Position = UDim2.new(0, 10, 0.5, 134),
	BackgroundColor3 = Color3.fromRGB(70, 160, 235),
	Text = "🎁 Starter Pack",
	Visible = false,
	Parent = gui,
}, function()
	offer.Visible = not offer.Visible
end)

Remotes.OfferStarter.OnClientEvent:Connect(function()
	offer.Visible = true
end)

-- Shop menu: every Robux item in one list. Packs first (with exactly what is
-- inside), then boosts. Only products that exist are listed, and Roblox's own
-- confirm prompt always comes before any purchase.
local Mutations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mutations"))
local Bugs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bugs"))
local boostWindow = make("Frame", {
	Size = UDim2.fromOffset(440, 470),
	Position = UDim2.new(0.5, -220, 0.5, -235),
	BackgroundColor3 = Color3.fromRGB(60, 45, 20),
	Visible = false,
	ZIndex = 6,
	Parent = gui,
}, { corner(18), make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(255, 215, 0) }) })
window(boostWindow, Color3.fromRGB(165, 105, 25))
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Shop", TextColor3 = Color3.fromRGB(255, 215, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = boostWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", ZIndex = 6, Parent = boostWindow }, function()
	boostWindow.Visible = false
end)
local shopList = make("ScrollingFrame", {
	Size = UDim2.new(1, -16, 1, -64),
	Position = UDim2.fromOffset(8, 56),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 6,
	Parent = boostWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })

-- The exact chances with and without the Luck boost, shown before buying.
local oddsParts = {}
for _, m in Mutations.List do
	if not m.swarmOnly and not m.nightOnly then
		table.insert(oddsParts, ("%s %g%% to %g%%"):format(m.name, m.chance * 100, m.chance * 200))
	end
end
local luckOdds = "Chances: " .. table.concat(oddsParts, ", ")

local order = 0
local function shopRow(height, color, edge)
	order += 1
	return make("Frame", {
		Size = UDim2.new(1, -16, 0, height),
		LayoutOrder = order,
		BackgroundColor3 = color,
		ZIndex = 6,
		Parent = shopList,
	}, { corner(12), gradient(0.6), outline(2.5, edge) })
end

local function shopHeader(label)
	order += 1
	return text({ Size = UDim2.new(1, -16, 0, 24), LayoutOrder = order, Text = label, TextColor3 = Color3.fromRGB(255, 225, 130), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = shopList })
end

-- Winter Pass (December). One row with progress and the Premium button, then
-- one row per tier: free reward on the left, premium reward on the right.
-- Every reward is listed here before buying; nothing on it is random.
local Season = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Season"))
local passInfo = Season.info(os.time()) -- this month's pass
local passProduct = Products[passInfo.product]
local passParts = { shopHeader(passInfo.icon .. " " .. passInfo.name:upper()) }
local ICE, ICE_EDGE = Color3.fromRGB(40, 90, 135), Color3.fromRGB(170, 230, 255)
local passTop = shopRow(96, ICE, ICE_EDGE)
table.insert(passParts, passTop)
local passTitle = text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "Tier 0", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = passTop })
local passBar = make("Frame", { Size = UDim2.new(1, -160, 0, 16), Position = UDim2.fromOffset(10, 36), BackgroundColor3 = Color3.fromRGB(20, 40, 65), ZIndex = 6, Parent = passTop }, { corner(8) })
local passFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(120, 230, 255), ZIndex = 7, Parent = passBar }, { corner(8) })
local passNote = text({ Size = UDim2.new(1, -150, 0, 34), Position = UDim2.fromOffset(10, 56), Text = "", TextColor3 = Color3.fromRGB(215, 240, 255), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = passTop })
local passBuy = button({ Size = UDim2.fromOffset(124, 60), Position = UDim2.new(1, -134, 0.5, -30), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = "PREMIUM", ZIndex = 6, Parent = passTop }, function()
	local season = state and state.season
	if season and season.active and not season.premium and passProduct and passProduct.id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, passProduct.id)
	end
end)
do
	local head = shopRow(22, Color3.fromRGB(30, 60, 95), ICE_EDGE)
	table.insert(passParts, head)
	text({ Size = UDim2.new(0.5, -30, 1, 0), Position = UDim2.fromOffset(40, 0), Text = "FREE", TextColor3 = Color3.fromRGB(150, 255, 170), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = head })
	text({ Size = UDim2.new(0.5, -20, 1, 0), Position = UDim2.new(0.5, 14, 0, 0), Text = "⭐ PREMIUM", TextColor3 = Color3.fromRGB(255, 220, 90), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = head })
end
local passTiers = {} -- [tier] = { row, free, premium }
for tier, rewards in passInfo.tiers do
	local row = shopRow(30, ICE, ICE_EDGE)
	table.insert(passParts, row)
	text({ Size = UDim2.fromOffset(28, 30), Position = UDim2.fromOffset(6, 0), Text = tostring(tier), TextColor3 = Color3.fromRGB(170, 230, 255), ZIndex = 6, Parent = row })
	local free = text({ Size = UDim2.new(0.5, -30, 1, -6), Position = UDim2.fromOffset(40, 3), Text = Season.describe(rewards.free), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	local premium = text({ Size = UDim2.new(0.5, -20, 1, -6), Position = UDim2.new(0.5, 14, 0, 3), Text = Season.describe(rewards.premium), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	passTiers[tier] = { row = row, free = free, premium = premium, rewards = rewards }
end

local function renderPass()
	local season = state and state.season
	-- If the month changed while playing, the list is rebuilt on the next join.
	local active = season ~= nil and season.active == true and season.id == passInfo.id
	for _, part in passParts do
		part.Visible = active
	end
	if not active then
		return
	end
	local max = #passInfo.tiers
	passTitle.Text = ("Tier %d / %d"):format(season.tier, max)
	passFill.Size = UDim2.fromScale(season.tier >= max and 1 or math.clamp(season.xp / season.need, 0, 1), 1)
	passNote.Text = ("Play to fill the bar. %d day%s left."):format(season.daysLeft, season.daysLeft == 1 and "" or "s")
	local canBuy = passProduct ~= nil and passProduct.id ~= 0
	passBuy.Visible = season.premium or canBuy
	passBuy.Text = season.premium and "⭐ PREMIUM ON" or ("⭐ PREMIUM\n%d Robux"):format(passProduct and passProduct.price or 0)
	passBuy.BackgroundColor3 = season.premium and Color3.fromRGB(60, 140, 230) or Color3.fromRGB(80, 190, 80)
	for tier, entry in passTiers do
		local reached = season.tier >= tier
		entry.free.Text = (reached and "✅ " or "") .. Season.describe(entry.rewards.free)
		entry.premium.Text = (reached and season.premium and "✅ " or (season.premium and "" or "🔒 ")) .. Season.describe(entry.rewards.premium)
		entry.row.BackgroundColor3 = reached and Color3.fromRGB(45, 120, 110) or ICE
	end
end

-- Agent Thorn's store (Department of Garden Defense): everything for
-- defending a garden, all for Coins. Opens at his counter beside the plaza.
local defenseWindow = make("Frame", {
	Size = UDim2.fromOffset(440, 470),
	Position = UDim2.new(0.5, -220, 0.5, -235),
	BackgroundColor3 = Color3.fromRGB(25, 32, 52),
	Visible = false,
	ZIndex = 6,
	Parent = gui,
}, { corner(18), make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(235, 195, 70) }) })
window(defenseWindow, Color3.fromRGB(45, 60, 100))
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "★ Garden Defense", TextColor3 = Color3.fromRGB(235, 195, 70), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = defenseWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", ZIndex = 6, Parent = defenseWindow }, function()
	defenseWindow.Visible = false
end)
local defenseList = make("ScrollingFrame", {
	Size = UDim2.new(1, -16, 1, -64),
	Position = UDim2.fromOffset(8, 56),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 6,
	Parent = defenseWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
Remotes:WaitForChild("OpenDefense").OnClientEvent:Connect(function()
	defenseWindow.Visible = true
end)
local mainShopList = shopList
shopList = defenseList -- the rows below are built into Agent Thorn's window

-- Water blaster: held by everyone, sprays attackers by itself. Coins only.
shopHeader("WATER BLASTER")
local blasterRow = shopRow(64, Color3.fromRGB(35, 90, 140), Color3.fromRGB(110, 200, 255))
local blasterTitle = text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🔫 Water Blaster", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = blasterRow })
local blasterNote = text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "Run up to attackers and it sprays them.", TextColor3 = Color3.fromRGB(210, 235, 255), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = blasterRow })
local blasterButton = button({ Size = UDim2.fromOffset(124, 48), Position = UDim2.new(1, -134, 0.5, -24), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "UPGRADE", ZIndex = 6, Parent = blasterRow }, function()
	Remotes:WaitForChild("UpgradeBlaster"):FireServer()
end)
local confettiCoins = "💰 " .. tostring(Bugs.Confetti.cost):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
local confettiRow = shopRow(64, Color3.fromRGB(120, 50, 110), Color3.fromRGB(255, 200, 40))
text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🎉 Confetti Blaster", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = confettiRow })
text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "Get close: one POP hits 5 attackers.", TextColor3 = Color3.fromRGB(255, 225, 245), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = confettiRow })
local confettiButton = button({ Size = UDim2.fromOffset(124, 48), Position = UDim2.new(1, -134, 0.5, -24), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = confettiCoins, ZIndex = 6, Parent = confettiRow }, function()
	Remotes:WaitForChild("UpgradeBlaster"):FireServer("confetti")
end)
-- The same blaster for Robux, shown until it is owned.
local confettiRobux = button({ Size = UDim2.fromOffset(124, 26), Position = UDim2.new(1, -134, 0, 34), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = ("or %d Robux"):format(Products.ConfettiBlaster.price), Visible = false, ZIndex = 6, Parent = confettiRow }, function()
	MarketplaceService:PromptProductPurchase(player, Products.ConfettiBlaster.id)
end)
local function renderBlaster()
	local b = state and state.blaster
	if not b then
		return
	end
	if b.confettiOwned then
		confettiButton.Text = b.confettiOn and "ON (tap: water)" or "USE"
		confettiButton.BackgroundColor3 = b.confettiOn and Color3.fromRGB(60, 140, 230) or Color3.fromRGB(80, 190, 80)
		confettiButton.Size = UDim2.fromOffset(124, 48)
		confettiButton.Position = UDim2.new(1, -134, 0.5, -24)
		confettiRobux.Visible = false
	else
		confettiButton.Text = confettiCoins
		confettiButton.Size = UDim2.fromOffset(124, 26)
		confettiButton.Position = UDim2.new(1, -134, 0, 5)
		confettiRobux.Visible = Products.ConfettiBlaster.id ~= 0
		confettiButton.BackgroundColor3 = (state.coins or 0) >= Bugs.Confetti.cost and Color3.fromRGB(245, 180, 30) or Color3.fromRGB(90, 90, 90)
	end
	blasterTitle.Text = ("🔫 %s  (power %d)"):format(b.name, b.damage)
	if b.nextName then
		blasterNote.Text = ("Next: %s (power %d)"):format(b.nextName, b.nextDamage)
		blasterButton.Text = ("💰 %s"):format(tostring(b.nextCost):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
		blasterButton.BackgroundColor3 = (state.coins or 0) >= b.nextCost and Color3.fromRGB(245, 180, 30) or Color3.fromRGB(90, 90, 90)
	else
		blasterNote.Text = "The best blaster there is!"
		blasterButton.Text = "MAX"
		blasterButton.BackgroundColor3 = Color3.fromRGB(60, 140, 230)
	end
end

-- Garden gnomes: bought with Coins, or dropped by attackers. The row is only
-- built while gnomes are switched on (Gnomes.Enabled).
local Gnomes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gnomes"))
local renderGnomes = function() end
if Gnomes.Enabled then
	shopHeader("GARDEN GNOMES")
	local gnomeRow = shopRow(64, Color3.fromRGB(110, 50, 50), Color3.fromRGB(255, 130, 110))
	local gnomeTitle = text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🧙 Gnome Crate", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = gnomeRow })
	text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "One gnome. Gnomes fight attackers in your garden.", TextColor3 = Color3.fromRGB(255, 220, 210), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = gnomeRow })
	local gnomeButton = button({ Size = UDim2.fromOffset(124, 48), Position = UDim2.new(1, -134, 0.5, -24), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "💰 5,000", ZIndex = 6, Parent = gnomeRow }, function()
		Remotes:WaitForChild("BuyGnome"):FireServer()
	end)
	function renderGnomes()
		local g = state and state.gnomes
		if not g then
			return
		end
		local have = 0
		for _, info in Gnomes.List do
			if (g.owned[info.name] or 0) > 0 then
				have += 1
			end
		end
		gnomeTitle.Text = ("🧙 Gnome Crate  (%d of %d found)"):format(have, #Gnomes.List)
		gnomeButton.BackgroundColor3 = (state.coins or 0) >= Gnomes.CrateCost and Color3.fromRGB(245, 180, 30) or Color3.fromRGB(90, 90, 90)
	end
end

-- Fence and robot, also at Agent Thorn's.
local function coinsText(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
shopHeader("FENCE")
local fenceRow = shopRow(64, Color3.fromRGB(80, 70, 55), Color3.fromRGB(210, 180, 130))
local fenceTitle = text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🧱 Fence", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = fenceRow })
local fenceNote = text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "", TextColor3 = Color3.fromRGB(240, 225, 200), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = fenceRow })
local fenceButton = button({ Size = UDim2.fromOffset(124, 48), Position = UDim2.new(1, -134, 0.5, -24), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "", ZIndex = 6, Parent = fenceRow }, function()
	Remotes:WaitForChild("DefenseBuy"):FireServer("fence")
end)
shopHeader("ROBOT")
local robotRow = shopRow(64, Color3.fromRGB(60, 65, 80), Color3.fromRGB(255, 90, 90))
text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🤖 Personal Robot", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = robotRow })
text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "Guards your garden for 15 minutes.", TextColor3 = Color3.fromRGB(220, 225, 240), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = robotRow })
button({ Size = UDim2.fromOffset(124, 48), Position = UDim2.new(1, -134, 0.5, -24), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "💰 " .. coinsText(Bugs.PersonalCost), ZIndex = 6, Parent = robotRow }, function()
	Remotes:WaitForChild("DefenseBuy"):FireServer("robot")
end)
local function renderFence()
	local f = state and state.fence
	if not f then
		return
	end
	fenceTitle.Text = ("🧱 %s Fence"):format(f.name)
	if f.hurt then
		fenceNote.Text = "Your fence is damaged."
		fenceButton.Text = "FIX 💰 " .. coinsText(f.repair)
	elseif f.nextName then
		fenceNote.Text = ("Next: %s Fence"):format(f.nextName)
		fenceButton.Text = "💰 " .. coinsText(f.nextCost)
	else
		fenceNote.Text = "The strongest fence there is!"
		fenceButton.Text = "MAX"
	end
end
shopList = mainShopList

-- In the Shop, one line pointing at the store.
shopHeader("DEFENSE")
do
	local row = shopRow(44, Color3.fromRGB(35, 45, 70), Color3.fromRGB(235, 195, 70))
	text({ Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), Text = "★ Blasters, fences, robots: see Agent Thorn upstairs in the mall", TextColor3 = Color3.fromRGB(240, 225, 170), ZIndex = 6, Parent = row })
end

-- Designer Dash's store (Garden Decor): furniture for behind your garden.
local DecorData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Decor"))
local decorWindow = make("Frame", {
	Size = UDim2.fromOffset(440, 470),
	Position = UDim2.new(0.5, -220, 0.5, -235),
	BackgroundColor3 = Color3.fromRGB(25, 70, 70),
	Visible = false,
	ZIndex = 6,
	Parent = gui,
}, { corner(18), make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(120, 255, 220) }) })
window(decorWindow, Color3.fromRGB(40, 130, 125))
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "🪑 Garden Decor", TextColor3 = Color3.fromRGB(170, 255, 235), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = decorWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", ZIndex = 6, Parent = decorWindow }, function()
	decorWindow.Visible = false
end)
local decorList = make("ScrollingFrame", {
	Size = UDim2.new(1, -16, 1, -64),
	Position = UDim2.fromOffset(8, 56),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 6,
	Parent = decorWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
Remotes:WaitForChild("OpenDecor").OnClientEvent:Connect(function()
	decorWindow.Visible = true
end)
Remotes:WaitForChild("OpenBoutique").OnClientEvent:Connect(function()
	boostWindow.Visible = true
end)
shopList = decorList
local decorRows = {} -- [name] = { buy, store, title, item }
local decorTop = shopRow(50, Color3.fromRGB(30, 80, 80), Color3.fromRGB(120, 255, 220))
local decorSpace = text({ Size = UDim2.new(1, -150, 1, -8), Position = UDim2.fromOffset(10, 4), Text = "Backyard", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = decorTop })
local decorFix = button({ Size = UDim2.fromOffset(124, 38), Position = UDim2.new(1, -134, 0, 6), BackgroundColor3 = Color3.fromRGB(235, 110, 60), Text = "FIX ALL", Visible = false, ZIndex = 6, Parent = decorTop }, function()
	Remotes:WaitForChild("DecorBuy"):FireServer("", "fixall")
end)
for _, item in DecorData.List do
	local row = shopRow(50, Color3.fromRGB(35, 95, 95), item.color)
	make("Frame", { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = item.color, ZIndex = 6, Parent = row }, { corner(8) })
	local title = text({ Size = UDim2.new(1, -230, 0, 24), Position = UDim2.fromOffset(48, 4), Text = item.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	text({ Size = UDim2.new(1, -230, 0, 16), Position = UDim2.fromOffset(48, 29), Text = item.earn and (item.earn .. " in the Wilds") or item.seat and "You can sit on it" or "Looks only", TextColor3 = Color3.fromRGB(200, 240, 235), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	local buy = button({ Size = UDim2.fromOffset(110, 38), Position = UDim2.new(1, -120, 0, 6), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "", ZIndex = 6, Parent = row }, function()
		Remotes:WaitForChild("DecorBuy"):FireServer(item.name, "buy")
	end)
	-- Puts one of these into storage (it can be placed again for free).
	local store = button({ Size = UDim2.fromOffset(44, 38), Position = UDim2.new(1, -170, 0, 6), BackgroundColor3 = Color3.fromRGB(110, 110, 120), Text = "📦", Visible = false, ZIndex = 6, Parent = row }, function()
		Remotes:WaitForChild("DecorBuy"):FireServer(item.name, "store")
	end)
	decorRows[item.name] = { buy = buy, store = store, title = title, item = item }
end
shopList = mainShopList
local function renderDecor()
	local view = state and state.decor
	if not view or not view.placed then
		return
	end
	decorSpace.Text = ("🏡 Backyard: %d of %d spots used"):format(view.cells - view.free, view.cells)
	decorFix.Visible = view.broken > 0
	decorFix.Text = ("FIX %d 💰 %s"):format(view.broken, coinsText(view.broken * DecorData.RemoteFixCost))
	for name, row in decorRows do
		local placed = view.placed[name] or 0
		local stored = view.stored[name] or 0
		row.title.Text = placed > 0 and ("%s  x%d"):format(name, placed) or name
		row.store.Visible = placed > 0
		if stored > 0 then
			row.buy.Text = ("PLACE (%d)"):format(stored)
			row.buy.BackgroundColor3 = Color3.fromRGB(80, 190, 80)
		else
			row.buy.Text = row.item.earn and "EARN IT" or ("💰 " .. coinsText(row.item.cost))
			row.buy.BackgroundColor3 = (state.coins or 0) >= row.item.cost and Color3.fromRGB(245, 180, 30) or Color3.fromRGB(90, 90, 90)
		end
	end
end

-- Chef Crumb's snack cart: silly looks-only effects for Coins.
local SnackData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Snacks"))
local snackWindow = make("Frame", {
	Size = UDim2.fromOffset(420, 400),
	Position = UDim2.new(0.5, -210, 0.5, -200),
	BackgroundColor3 = Color3.fromRGB(110, 40, 40),
	Visible = false,
	ZIndex = 6,
	Parent = gui,
}, { corner(18), make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(255, 235, 170) }) })
window(snackWindow, Color3.fromRGB(200, 60, 60))
local snackTitle = text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "🍦 Snacks", TextColor3 = Color3.fromRGB(255, 240, 200), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = snackWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", ZIndex = 6, Parent = snackWindow }, function()
	snackWindow.Visible = false
end)
local snackList = make("ScrollingFrame", {
	Size = UDim2.new(1, -16, 1, -64),
	Position = UDim2.fromOffset(8, 56),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 6,
	Parent = snackWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
Remotes:WaitForChild("OpenSnacks").OnClientEvent:Connect(function()
	snackWindow.Visible = true
end)
shopList = snackList
for _, snack in SnackData.List do
	local row = shopRow(54, Color3.fromRGB(140, 60, 55), snack.color)
	text({ Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(6, 5), Text = snack.icon, ZIndex = 6, Parent = row })
	text({ Size = UDim2.new(1, -200, 0, 24), Position = UDim2.fromOffset(56, 4), Text = snack.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	text({ Size = UDim2.new(1, -200, 0, 18), Position = UDim2.fromOffset(56, 30), Text = snack.effect .. " for 3 minutes", TextColor3 = Color3.fromRGB(255, 225, 200), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	button({ Size = UDim2.fromOffset(124, 40), Position = UDim2.new(1, -134, 0, 7), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "💰 " .. tostring(snack.cost), ZIndex = 6, Parent = row }, function()
		Remotes:WaitForChild("BuySnack"):FireServer(snack.name)
		snackWindow.Visible = false -- so you can see yourself
	end)
end
shopList = mainShopList
local function renderSnack()
	local snack = state and state.snack
	local left = snack and (snack.untilTime - (state.now or os.time())) or 0
	snackTitle.Text = left > 0 and ("🍦 Snacks  (%s: %d:%02d)"):format(snack.name, left // 60, left % 60) or "🍦 Snacks"
end

-- Server Party: 2x Coins for everyone on the server.
shopHeader("PARTY")
local partyRow = shopRow(64, Color3.fromRGB(120, 60, 130), Color3.fromRGB(255, 215, 0))
text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🎉 Server Party", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = partyRow })
local partyNote = text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "2x Coins for EVERYONE here for 15 minutes.", TextColor3 = Color3.fromRGB(255, 230, 250), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = partyRow })
button({ Size = UDim2.fromOffset(124, 48), Position = UDim2.new(1, -134, 0.5, -24), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = ("%d Robux"):format(Products.ServerParty.price), ZIndex = 6, Parent = partyRow }, function()
	MarketplaceService:PromptProductPurchase(player, Products.ServerParty.id)
end)
local fireworksRow = shopRow(64, Color3.fromRGB(50, 50, 110), Color3.fromRGB(255, 120, 200))
local fireworksTitle = text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "🎆 Fireworks", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = fireworksRow })
text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 34), Text = "Looks only. Everyone sees them!", TextColor3 = Color3.fromRGB(225, 225, 255), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = fireworksRow })
local fireworksLaunch = button({ Size = UDim2.fromOffset(124, 26), Position = UDim2.new(1, -134, 0, 5), BackgroundColor3 = Color3.fromRGB(245, 180, 30), Text = "LAUNCH", ZIndex = 6, Parent = fireworksRow }, function()
	Remotes:WaitForChild("LaunchFireworks"):FireServer()
end)
button({ Size = UDim2.fromOffset(124, 26), Position = UDim2.new(1, -134, 0, 34), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = ("%d for %d Robux"):format(Products.Fireworks.count, Products.Fireworks.price), ZIndex = 6, Parent = fireworksRow }, function()
	MarketplaceService:PromptProductPurchase(player, Products.Fireworks.id)
end)
local function renderParty()
	local store = state and state.store
	if not store then
		return
	end
	local left = (store.partyUntil or 0) - (state.now or os.time())
	partyNote.Text = left > 0 and ("PARTY ON! About %d min left. Buy to add 15."):format(math.ceil(left / 60)) or "2x Coins for EVERYONE here for 15 minutes."
	local count = store.fireworks or 0
	fireworksTitle.Text = ("🎆 Fireworks  x%d"):format(count)
	fireworksLaunch.BackgroundColor3 = count > 0 and Color3.fromRGB(245, 180, 30) or Color3.fromRGB(90, 90, 90)
end

-- Coin bundles: the exact amount is on the row.
shopHeader("COINS")
for _, bundle in Products.Coins do
	if bundle.id ~= 0 then
		local row = shopRow(44, Color3.fromRGB(110, 90, 30), Color3.fromRGB(255, 215, 0))
		text({ Size = UDim2.new(1, -150, 1, -8), Position = UDim2.fromOffset(10, 4), Text = "💰 " .. bundle.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		button({ Size = UDim2.fromOffset(124, 34), Position = UDim2.new(1, -134, 0, 5), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = ("%d Robux"):format(bundle.price), ZIndex = 6, Parent = row }, function()
			MarketplaceService:PromptProductPurchase(player, bundle.id)
		end)
	end
end

-- Packs
shopHeader("PACKS")
local packRows = {} -- [key] = { button, pack, product }
for _, pack in Products.Packs do
	local product = Products[pack.key]
	if product and product.id ~= 0 then
		local row = shopRow(40 + #pack.lines * 20, Color3.fromRGB(45, 95, 150), Color3.fromRGB(120, 200, 255))
		text({ Size = UDim2.new(1, -150, 0, 28), Position = UDim2.fromOffset(10, 4), Text = "🎁 " .. product.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		for i, line in pack.lines do
			text({ Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(14, 14 + i * 20), Text = (#pack.lines > 1 and "• " or "") .. line, TextColor3 = Color3.fromRGB(215, 235, 255), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		end
		local buy = button({ Size = UDim2.fromOffset(124, 50), Position = UDim2.new(1, -134, 0.5, -25), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = ("%d Robux"):format(product.price), ZIndex = 6, Parent = row }, function()
			local owned = pack.once and state and state.store and state.store.owned and state.store.owned[pack.key]
			if not owned then
				Products.prompt(MarketplaceService, player, product)
			end
		end)
		packRows[pack.key] = { button = buy, pack = pack, product = product }
	end
end

-- Boosts
shopHeader("BOOSTS")
local boostRows = {} -- [key] = { frame, status, product }
for _, key in Products.BoostOrder do
	local product = Products[key]
	if product.id ~= 0 then
		local row = shopRow(84, Color3.fromRGB(110, 84, 38), Color3.fromRGB(255, 200, 70))
		text({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), Text = "⚡ " .. product.name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		text({ Size = UDim2.new(1, -150, 0, 30), Position = UDim2.fromOffset(10, 30), Text = key == "LuckBoost" and (product.text .. "\n" .. luckOdds) or product.text, TextColor3 = Color3.fromRGB(235, 220, 190), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		local status = text({ Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(10, 62), Text = "", TextColor3 = Color3.fromRGB(120, 255, 120), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		button({ Size = UDim2.fromOffset(124, 50), Position = UDim2.new(1, -134, 0, 17), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = ("%d Robux"):format(product.price), ZIndex = 6, Parent = row }, function()
			MarketplaceService:PromptProductPurchase(player, product.id)
		end)
		boostRows[key] = { frame = row, status = status, product = product }
	end
end

-- Garden skins: looks only. Buy once, then tap to put it on or take it off.
local Cosmetics = require(Shared:WaitForChild("Cosmetics"))
local skinRows = {} -- [name] = { button, product }
local holidayEnds = {} -- [holiday key] = "February 14"
for _, holiday in require(Shared:WaitForChild("Holidays")).List do
	holidayEnds[holiday.key] = holiday.ends
end
shopHeader("GARDEN SKINS (looks only)")
for _, name in Cosmetics.SkinOrder do
	local skin = Cosmetics.Skins[name]
	local product = skin.product and Products[skin.product] or nil
	if skin.earn or (product and product.id ~= 0) then
		local row = shopRow(60, Color3.fromRGB(95, 55, 110), skin.glow)
		row.Visible = not skin.holiday and not skin.featured
		make("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = skin.lawn, ZIndex = 6, Parent = row }, { corner(10), outline(2, skin.glow) })
		text({ Size = UDim2.new(1, -200, 0, 26), Position = UDim2.fromOffset(58, 4), Text = product and product.name or (name .. " Garden"), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		text({ Size = UDim2.new(1, -200, 0, 20), Position = UDim2.fromOffset(58, 32), Text = skin.text .. (holidayEnds[skin.holiday or ""] and (". Sold until " .. holidayEnds[skin.holiday]) or "") .. (skin.featured and ". This week only, until Friday" or ""), TextColor3 = Color3.fromRGB(235, 215, 245), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
		local buy = button({ Size = UDim2.fromOffset(124, 44), Position = UDim2.new(1, -134, 0, 8), BackgroundColor3 = Color3.fromRGB(80, 190, 80), Text = product and ("%d Robux"):format(product.price) or "LOCKED", ZIndex = 6, Parent = row }, function()
			local c = state and state.store and state.store.cosmetics
			if c and c.skins and c.skins[name] then
				Remotes:WaitForChild("SetSkin"):FireServer(name)
			elseif product then
				MarketplaceService:PromptProductPurchase(player, product.id)
			end
		end)
		skinRows[name] = { button = buy, product = product, earn = skin.earn, frame = row, holiday = skin.holiday, featured = skin.featured }
	end
end

-- Pet outfits: looks only. All your equipped pets wear what is switched on.
local wearRows = {} -- [name] = { button, info }
shopHeader("PET OUTFITS (looks only)")
for _, name in Cosmetics.WearOrder do
	local info = Cosmetics.Wear[name]
	local row = shopRow(46, Color3.fromRGB(55, 85, 110), Color3.fromRGB(140, 200, 255))
	text({ Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(10, 3), Text = "🎩 " .. name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	text({ Size = UDim2.new(1, -200, 0, 16), Position = UDim2.fromOffset(12, 26), Text = info.earn and ("Free: " .. info.earn) or ("In the " .. info.text), TextColor3 = Color3.fromRGB(210, 230, 245), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	local toggle = button({ Size = UDim2.fromOffset(124, 34), Position = UDim2.new(1, -134, 0, 6), BackgroundColor3 = Color3.fromRGB(90, 90, 90), Text = "LOCKED", ZIndex = 6, Parent = row }, function()
		local c = state and state.store and state.store.cosmetics
		if c and c.wear and c.wear[name] then
			Remotes:WaitForChild("ToggleWear"):FireServer(name)
		end
	end)
	wearRows[name] = { button = toggle, info = info }
end

-- Meteor Shower looks (Silly Meteor Pack). Looks only.
local meteorRows = {}
shopHeader("METEOR LOOKS (looks only)")
for _, name in Cosmetics.MeteorOrder do
	local row = shopRow(46, Color3.fromRGB(110, 70, 40), Color3.fromRGB(255, 170, 80))
	text({ Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(10, 3), Text = Cosmetics.Meteors[name].icon .. " " .. name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	text({ Size = UDim2.new(1, -200, 0, 16), Position = UDim2.fromOffset(12, 26), Text = "In the Silly Meteor Pack", TextColor3 = Color3.fromRGB(245, 225, 200), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Parent = row })
	local toggle = button({ Size = UDim2.fromOffset(124, 34), Position = UDim2.new(1, -134, 0, 6), BackgroundColor3 = Color3.fromRGB(90, 90, 90), Text = "LOCKED", ZIndex = 6, Parent = row }, function()
		local c = state and state.store and state.store.cosmetics
		if c and c.meteorLooks and c.meteorLooks[name] then
			Remotes:WaitForChild("ToggleWear"):FireServer("meteor:" .. name)
		end
	end)
	meteorRows[name] = toggle
end

-- Pets note: Robux eggs and Pick a Pet live at Rancher Roy.
shopHeader("PETS")
do
	local row = shopRow(44, Color3.fromRGB(70, 55, 95), Color3.fromRGB(190, 150, 255))
	text({ Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), Text = "🥚 Eggs and pets: visit Rancher Roy in the plaza", TextColor3 = Color3.fromRGB(230, 215, 255), ZIndex = 6, Parent = row })
end

-- Always on screen.
local boostButton = button({
	Size = UDim2.fromOffset(140, 42), -- left menu column, slot 4
	Position = UDim2.new(0, 10, 0.5, -176),
	BackgroundColor3 = Color3.fromRGB(245, 180, 30),
	Text = "🛒 Shop",
	Visible = next(boostRows) ~= nil or next(packRows) ~= nil,
	Parent = gui,
}, function()
	boostWindow.Visible = not boostWindow.Visible
end)

-- Invite friends: Roblox's own invite window. A friend who joins is put on
-- your team by the server.
local SocialService = game:GetService("SocialService")
local teamButton = button({
	Size = UDim2.fromOffset(140, 42), -- left menu column, slot 5
	Position = UDim2.new(0, 10, 0.5, -128),
	BackgroundColor3 = Color3.fromRGB(70, 160, 235),
	Text = "👥 Team",
	Parent = gui,
}, function()
	task.spawn(function()
		local ok, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and canInvite then
			pcall(function()
				SocialService:PromptGameInvite(player)
			end)
		end
	end)
end)
boostButton:SetAttribute("SideMenu", true)
teamButton:SetAttribute("SideMenu", true)

-- Time left on running boosts, on each row and on the Boosts button.
task.spawn(function()
	while true do
		local store = state and state.store
		local offset = state and ((state.now or os.time()) - os.time()) or 0
		local running = 0
		for key, row in boostRows do
			local untilTime = store and store.boosts and row.product.boost and store.boosts[row.product.boost] or 0
			local left = untilTime - (os.time() + offset)
			if left > 0 then
				running += 1
				row.status.Text = ("ON  %d:%02d left"):format(left // 60, left % 60)
			else
				row.status.Text = ""
			end
			if key == "LuckBoost" then
				row.frame.Visible = store ~= nil and store.luckAllowed == true
			end
		end
		boostButton.Text = running > 0 and ("🛒 Shop (%d on)"):format(running) or "🛒 Shop"
		renderPass()
		renderBlaster()
		renderGnomes()
		renderFence()
		renderDecor()
		renderParty()
		renderSnack()
		local cosmetics = store and store.cosmetics
		for name, row in skinRows do
			local owned = cosmetics ~= nil and cosmetics.skins ~= nil and cosmetics.skins[name] == true
			local on = owned and cosmetics.skin == name
			if row.featured then
				-- Featured skins: listed only in their week, or once owned.
				row.frame.Visible = owned or Cosmetics.featured(state ~= nil and state.now or os.time()) == name
			end
			if row.holiday then
				-- Holiday skins: listed only during their event, or once owned.
				row.frame.Visible = owned or (state ~= nil and state.holiday ~= nil and state.holiday.key == row.holiday)
			end
			row.button.Text = on and "ON (tap: off)" or (owned and "USE" or (row.product and ("%d Robux"):format(row.product.price) or row.earn))
			row.button.BackgroundColor3 = on and Color3.fromRGB(60, 140, 230) or ((owned or row.product) and Color3.fromRGB(80, 190, 80) or Color3.fromRGB(90, 90, 90))
		end
		for name, row in wearRows do
			local owned = cosmetics ~= nil and cosmetics.wear ~= nil and cosmetics.wear[name] == true
			local on = owned and cosmetics.wearOn ~= nil and cosmetics.wearOn[name] == true
			row.button.Text = on and "ON" or (owned and "OFF" or "LOCKED")
			row.button.BackgroundColor3 = on and Color3.fromRGB(60, 140, 230) or (owned and Color3.fromRGB(80, 190, 80) or Color3.fromRGB(90, 90, 90))
		end
		for name, toggle in meteorRows do
			local owned = cosmetics ~= nil and cosmetics.meteorLooks ~= nil and cosmetics.meteorLooks[name] == true
			local on = owned and cosmetics.meteorLook == name
			toggle.Text = on and "ON" or (owned and "USE" or "LOCKED")
			toggle.BackgroundColor3 = on and Color3.fromRGB(60, 140, 230) or (owned and Color3.fromRGB(80, 190, 80) or Color3.fromRGB(90, 90, 90))
		end
		for key, row in packRows do
			local owned = row.pack.once and store ~= nil and store.owned ~= nil and store.owned[key] == true
			row.button.Text = owned and "OWNED" or ("%d Robux"):format(row.product.price)
			row.button.BackgroundColor3 = owned and Color3.fromRGB(90, 90, 90) or Color3.fromRGB(80, 190, 80)
		end
		task.wait(1)
	end
end)

-- Render -------------------------------------------------------------------
local function render()
	if not state or not state.swarm then
		return
	end
	local swarm = state.swarm
	bugLabel.Visible = swarm.active and swarm.bugs > 0
	if swarm.tutorial then
		-- More bugs keep coming in the opening attack, so "left" would be wrong.
		bugLabel.Text = ("%d bug%s in your garden"):format(swarm.bugs, swarm.bugs == 1 and "" or "s")
	else
		bugLabel.Text = swarm.bugs == 1 and "1 enemy left" or ("%d enemies left"):format(swarm.bugs)
	end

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
	starterButton.Visible = false -- the Starter Pack now lives in the Shop menu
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
