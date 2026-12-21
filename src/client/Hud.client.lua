-- Player HUD: coins, backpack, seed hotbar, Seed Shop window and toasts.
-- Built in code so it works with no Studio UI assets. Restyle freely later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local Seeds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Seeds"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local state = nil

-- Helpers ---------------------------------------------------------------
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

local function stroke()
	return make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(30, 30, 30), Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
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

local function short(n)
	if n >= 1e9 then
		return ("%.1fB"):format(n / 1e9)
	elseif n >= 1e6 then
		return ("%.1fM"):format(n / 1e6)
	elseif n >= 1e4 then
		return ("%.1fK"):format(n / 1e3)
	end
	return tostring(math.floor(n))
end

local gui = make("ScreenGui", { Name = "FarmHud", ResetOnSpawn = false, IgnoreGuiInset = false })

-- Top bar ---------------------------------------------------------------
-- A small pill: a gold coin with a number, and a bag with a count.
local topBar = make("Frame", {
	Size = UDim2.new(0, 230, 0, 34),
	Position = UDim2.new(0.5, -115, 0, 6),
	BackgroundColor3 = Color3.fromRGB(40, 40, 50),
	BackgroundTransparency = 0.25,
	Parent = gui,
}, { corner(17), gradient(), outline(2) })
make("Frame", {
	Size = UDim2.fromOffset(24, 24),
	Position = UDim2.fromOffset(8, 5),
	BackgroundColor3 = Color3.fromRGB(255, 205, 40),
	Parent = topBar,
}, {
	corner(12),
	make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(190, 130, 0) }),
	text({ Size = UDim2.fromScale(1, 1), Text = "$", TextColor3 = Color3.fromRGB(150, 95, 0) }),
})
local coinsLabel = text({ Size = UDim2.new(0, 90, 1, -8), Position = UDim2.fromOffset(38, 4), Text = "0", TextColor3 = Color3.fromRGB(255, 215, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = topBar })
local bagLabel = text({ Size = UDim2.new(0, 88, 1, -8), Position = UDim2.new(1, -96, 0, 4), Text = "🎒 0/50", TextXAlignment = Enum.TextXAlignment.Right, Parent = topBar })

local homeButton = make("TextButton", {
	Size = UDim2.fromOffset(140, 42), -- left menu column, slot 1 of 6 (see Menus.client.lua)
	Position = UDim2.new(0, 10, 0.5, -320),
	BackgroundColor3 = Color3.fromRGB(80, 175, 80),
	Font = Enum.Font.FredokaOne,
	Text = "🏡 Garden",
	TextScaled = true,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = gui,
}, { corner(10) })
styleButton(homeButton)
homeButton:SetAttribute("SideMenu", true)
homeButton.Activated:Connect(function()
	Remotes.GoHome:FireServer()
end)

local weekendBanner = text({
	Size = UDim2.new(0, 340, 0, 22),
	Position = UDim2.new(0.5, -170, 0, 44),
	Text = "SWARM WEEKEND: bugs are coming!",
	TextColor3 = Color3.fromRGB(255, 90, 90),
	Visible = false,
	Parent = gui,
})

-- Next-goal hint, so new players always know what to do ------------------
local goalLabel = text({
	Size = UDim2.new(0, 640, 0, 40),
	Position = UDim2.new(0.5, -320, 1, -134),
	Text = "",
	TextColor3 = Color3.fromRGB(255, 240, 120),
	BackgroundColor3 = Color3.fromRGB(20, 20, 30),
	BackgroundTransparency = 0.25,
	Parent = gui,
})
corner(12).Parent = goalLabel
outline(2).Parent = goalLabel
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = goalLabel })

local function nextGoal()
	return state.guide and state.guide.text or ""
end

-- Countdown to the next swarm (weekends) or raid (weekdays).
local clockOffset = 0
local function updateSwarmTimer()
	local swarm = state and state.swarm
	if not swarm then
		return
	end
	-- Boss fights: the banner calls everyone to the plaza, and on boss days it
	-- takes turns with the swarm countdown to show which boss is coming.
	local boss = state.boss
	if boss and boss.active and not swarm.active then
		weekendBanner.Text = ("BOSS: %s! Go to the plaza!"):format((boss.name or "Boss"):upper())
		weekendBanner.TextColor3 = Color3.fromRGB(255, 70, 70)
		return
	end
	if boss and boss.day and not boss.active and not swarm.active and (os.time() // 4) % 2 == 0 then
		local bossLeft = math.max(0, (boss.nextAt or 0) - (os.time() + clockOffset))
		weekendBanner.Text = ("BOSS: %s arrives in %d:%02d"):format(boss.nextName or "Boss", bossLeft // 60, bossLeft % 60)
		weekendBanner.TextColor3 = Color3.fromRGB(255, 110, 220)
		return
	end
	if swarm.active then
		weekendBanner.Text = swarm.tutorial and "BUGS ARE INVADING!" or ((swarm.label or "Bugs"):upper() .. "! Defend your garden!")
		weekendBanner.TextColor3 = Color3.fromRGB(255, 70, 70)
		return
	end
	local left = math.max(0, (swarm.nextWaveAt or 0) - (os.time() + clockOffset))
	local nextLabel = swarm.nextLabel or "Bugs"
	local what = state.swarmWeekend and ("SWARM WEEKEND: %s attack in"):format(nextLabel) or ("%s raid in"):format(nextLabel)
	if swarm.nextIsMega then
		what = ("MEGA %s attack on every garden in"):format(nextLabel)
	end
	weekendBanner.Text = ("%s %d:%02d"):format(what, left // 60, left % 60)
	weekendBanner.TextColor3 = left <= 30 and Color3.fromRGB(255, 70, 70)
		or (swarm.nextIsMega and Color3.fromRGB(255, 110, 220) or Color3.fromRGB(255, 190, 90))
end

-- Seed hotbar -----------------------------------------------------------
local hotbar = make("Frame", {
	Size = UDim2.new(1, -20, 0, 76),
	Position = UDim2.new(0, 10, 1, -86),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function renderHotbar()
	for _, child in hotbar:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for order, name in Seeds.Order do
		local count = state.seeds[name]
		if count and count > 0 then
			local info = Seeds.ByName[name]
			local selected = state.selected == name
			local button = make("TextButton", {
				Size = UDim2.fromOffset(76, 76),
				LayoutOrder = order,
				BackgroundColor3 = selected and Color3.fromRGB(255, 240, 160) or Color3.fromRGB(45, 45, 55),
				AutoButtonColor = true,
				Text = "",
				Parent = hotbar,
			}, {
				corner(12),
				gradient(),
				make("UIStroke", { Thickness = selected and 4 or 3, Color = Seeds.RarityColors[info.rarity], ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
				make("Frame", { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0.5, -15, 0, 5), BackgroundColor3 = info.color }, { corner(15), gradient(0.8), outline(2) }),
				text({ Size = UDim2.new(1, -6, 0, 20), Position = UDim2.new(0, 3, 0, 36), Text = name, TextColor3 = selected and Color3.new(0, 0, 0) or Color3.new(1, 1, 1) }),
				text({ Size = UDim2.new(1, -6, 0, 18), Position = UDim2.new(0, 3, 0, 56), Text = "x" .. count, TextColor3 = selected and Color3.new(0, 0, 0) or Color3.fromRGB(225, 225, 225) }),
			})
			if not selected then
				press(button) -- the selected seed already pulses with its own UIScale
			end
			if selected then
				-- The seed that will be planted glows and pulses, so nobody has to read.
				local stroke = button:FindFirstChildOfClass("UIStroke")
				stroke.Color = Color3.fromRGB(255, 255, 255)
				TweenService:Create(stroke, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 9, Color = Color3.fromRGB(255, 200, 0) }):Play()
				local scale = make("UIScale", { Scale = 1, Parent = button })
				TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.15 }):Play()
			end
			button.Activated:Connect(function()
				Remotes.SelectSeed:FireServer(name)
			end)
		end
	end
end

-- Seed Shop window -------------------------------------------------------
local shop = make("Frame", {
	Size = UDim2.new(0, 460, 0, 420),
	Position = UDim2.new(0.5, -230, 0.5, -210),
	BackgroundColor3 = Color3.fromRGB(35, 60, 35),
	Visible = false,
	Parent = gui,
}, { corner(16), stroke() })
window(shop, Color3.fromRGB(70, 165, 70))
text({ Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Seed Shop", TextXAlignment = Enum.TextXAlignment.Left, Parent = shop })
local restockLabel = text({ Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 53), Text = "", TextColor3 = Color3.fromRGB(200, 230, 200), TextXAlignment = Enum.TextXAlignment.Left, Parent = shop })
local closeButton = make("TextButton", {
	Size = UDim2.fromOffset(40, 40),
	Position = UDim2.new(1, -48, 0, 8),
	BackgroundColor3 = Color3.fromRGB(200, 60, 60),
	Text = "X",
	Font = Enum.Font.FredokaOne,
	TextScaled = true,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = shop,
}, { corner(8) })
styleButton(closeButton)
closeButton.Activated:Connect(function()
	shop.Visible = false
end)
local shopList = make("ScrollingFrame", {
	Size = UDim2.new(1, -24, 1, -88),
	Position = UDim2.fromOffset(12, 78),
	BackgroundTransparency = 1,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = shop,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }), listPadding() })

local toast -- forward declared

local function renderShop()
	for _, child in shopList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, item in state.shop.items do
		local info = Seeds.ByName[item.name]
		local row = make("Frame", {
			Size = UDim2.new(1, -12, 0, 60),
			LayoutOrder = order,
			BackgroundColor3 = Color3.fromRGB(38, 62, 38),
			Parent = shopList,
		}, {
			corner(12),
			gradient(0.6),
			make("UIStroke", { Thickness = 2.5, Color = Seeds.RarityColors[info.rarity] }),
			make("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(10, 11), BackgroundColor3 = info.color }, { corner(19), gradient(0.8), outline(2) }),
			text({ Size = UDim2.new(0, 200, 0, 28), Position = UDim2.fromOffset(58, 4), Text = item.name, TextXAlignment = Enum.TextXAlignment.Left }),
			text({ Size = UDim2.new(0, 200, 0, 22), Position = UDim2.fromOffset(58, 33), Text = ("%s  |  %d left"):format(info.rarity, item.left), TextColor3 = Seeds.RarityColors[info.rarity], TextXAlignment = Enum.TextXAlignment.Left }),
		})
		local canBuy = item.left > 0 and state.coins >= info.cost
		local buy = make("TextButton", {
			Size = UDim2.fromOffset(130, 40),
			Position = UDim2.new(1, -140, 0, 10),
			BackgroundColor3 = canBuy and Color3.fromRGB(80, 185, 80) or Color3.fromRGB(105, 105, 110),
			Font = Enum.Font.FredokaOne,
			Text = item.left > 0 and (short(info.cost) .. " Coins") or "Sold out",
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			Parent = row,
		}, { corner(10) })
		styleButton(buy)
		buy.Activated:Connect(function()
			local ok, message = Remotes.BuySeed:InvokeServer(item.name)
			if not ok and message then
				toast(message, Color3.fromRGB(255, 120, 120))
			end
		end)
	end
end

-- Toasts ----------------------------------------------------------------
local toastHolder = make("Frame", {
	Size = UDim2.new(0, 420, 0, 200),
	Position = UDim2.new(0.5, -210, 0, 96),
	BackgroundTransparency = 1,
	Parent = gui,
}, { make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Top }) })

local toastCount = 0
local showing = {} -- messages on screen now, so the same one never stacks up
function toast(message, color, big)
	if showing[message] then
		return
	end
	showing[message] = true
	toastCount += 1
	-- A dark see-through pill behind the words, sized to the message.
	local height = big and 46 or 34
	local wide = TextService:GetTextSize(message, height - 10, Enum.Font.FredokaOne, Vector2.new(2000, 200)).X
	local slot = make("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = toastCount,
		BackgroundTransparency = 1,
		Parent = toastHolder,
	})
	local pill = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -16),
		Size = UDim2.fromOffset(math.clamp(wide + 48, 90, 420), height),
		BackgroundColor3 = Color3.fromRGB(18, 18, 28),
		BackgroundTransparency = 1,
		Parent = slot,
	}, {
		corner(height / 2),
		make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
	local label = text({
		Size = UDim2.fromScale(1, 1),
		Text = message,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextTransparency = 1,
		Parent = pill,
	})
	local labelStroke = label:FindFirstChildOfClass("UIStroke")
	if labelStroke then
		labelStroke.Transparency = 1
	end
	-- Slide down and fade in.
	local fadeIn = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(pill, fadeIn, { Position = UDim2.new(0.5, 0, 0, 0), BackgroundTransparency = 0.25 }):Play()
	TweenService:Create(label, fadeIn, { TextTransparency = 0 }):Play()
	if labelStroke then
		TweenService:Create(labelStroke, fadeIn, { Transparency = 0.1 }):Play()
	end
	task.delay(big and 5 or 3, function()
		local fadeOut = TweenInfo.new(0.5)
		TweenService:Create(label, fadeOut, { TextTransparency = 1 }):Play()
		TweenService:Create(pill, fadeOut, { BackgroundTransparency = 1 }):Play()
		if labelStroke then
			TweenService:Create(labelStroke, fadeOut, { Transparency = 1 }):Play()
		end
		task.wait(0.5)
		showing[message] = nil
		slot:Destroy()
	end)
end

-- Level: a small pill beside the coins with the level and an XP bar.
local levelPill = make("Frame", {
	Size = UDim2.fromOffset(96, 24),
	Position = UDim2.new(0.5, 121, 0, 11), -- just right of the coin pill
	BackgroundColor3 = Color3.fromRGB(30, 34, 50),
	BackgroundTransparency = 0.2,
	Parent = gui,
}, { corner(11), outline(2) })
local levelFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(60, 150, 255), BorderSizePixel = 0, Parent = levelPill }, { corner(11) })
local levelLabel = text({ Size = UDim2.new(1, -8, 1, -2), Position = UDim2.fromOffset(4, 1), Text = "Level 1", ZIndex = 2, Parent = levelPill })

-- Wiring ----------------------------------------------------------------
local function render()
	if not state then
		return
	end
	if state.level then
		levelLabel.Text = ("Level %d"):format(state.level.level)
		levelFill.Size = UDim2.fromScale(math.clamp(state.level.xp / math.max(1, state.level.need), 0, 1), 1)
	end
	coinsLabel.Text = short(state.coins)
	bagLabel.Text = ("🎒 %d/%d"):format(state.backpackCount, state.backpackMax)
	bagLabel.TextColor3 = state.backpackCount >= state.backpackMax and Color3.fromRGB(255, 110, 110) or Color3.new(1, 1, 1)
	weekendBanner.Visible = true
	clockOffset = (state.now or os.time()) - os.time()
	updateSwarmTimer()
	goalLabel.Text = nextGoal()
	goalLabel.Visible = goalLabel.Text ~= "" and player:GetAttribute("GuideVisible") ~= false
	renderHotbar()
	if shop.Visible then
		renderShop()
	end
end

Remotes.StateChanged.OnClientEvent:Connect(function(newState)
	state = newState
	render()
end)

-- The hint text and the arrow always show and hide together.
player:GetAttributeChangedSignal("GuideVisible"):Connect(function()
	goalLabel.Visible = goalLabel.Text ~= "" and player:GetAttribute("GuideVisible") ~= false
end)

Remotes.Notify.OnClientEvent:Connect(function(message, color, big)
	toast(message, color, big)
end)

Remotes.OpenShop.OnClientEvent:Connect(function()
	shop.Visible = true
	if state then
		renderShop()
	end
end)

task.spawn(function()
	while true do
		if state then
			updateSwarmTimer()
		end
		if state and shop.Visible then
			local left = math.max(0, state.shop.restockAt - os.time())
			restockLabel.Text = ("New seeds in %d:%02d"):format(left // 60, left % 60)
		end
		task.wait(1)
	end
end)

-- Shrink the whole HUD on small screens (phones).
do
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local topItems = {}
	for _, item in { topBar, weekendBanner, toastHolder, levelPill } do
		topItems[item] = item.Position
	end
	local function fit()
		local camera = workspace.CurrentCamera
		if camera then
			uiScale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.45, 1)
		end
		-- The coin pill, level, raid timer and toasts sit at the very top of
		-- the screen, in the empty middle of Roblox's own top bar, instead of
		-- below it.
		local inset = game:GetService("GuiService"):GetGuiInset()
		local lift = math.max(0, (inset.Y - 6) / uiScale.Scale)
		for item, base in topItems do
			item.Position = UDim2.new(base.X.Scale, base.X.Offset, 0, base.Y.Offset - lift)
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
end

gui.Parent = player:WaitForChild("PlayerGui")
