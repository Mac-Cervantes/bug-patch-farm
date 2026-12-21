-- Daily menu (login calendar + quests) and the weather banner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared:WaitForChild("Daily"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local state = nil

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
local function clock(seconds)
	seconds = math.max(0, math.floor(seconds))
	return ("%dh %02dm"):format(seconds // 3600, (seconds % 3600) // 60)
end

local gui = make("ScreenGui", { Name = "DailyHud", ResetOnSpawn = false })

-- Weather banner (top right) ---------------------------------------------
local weatherBanner = make("Frame", {
	Size = UDim2.fromOffset(300, 56),
	Position = UDim2.new(1, -310, 0, 8),
	BackgroundColor3 = Color3.fromRGB(30, 40, 70),
	BackgroundTransparency = 0.15,
	Visible = false,
	Parent = gui,
}, { corner(14), gradient(0.65), outline(2.5) })
local weatherTitle = text({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 4), Text = "", Parent = weatherBanner })
local weatherSub = text({ Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 32), Text = "", TextColor3 = Color3.fromRGB(210, 220, 255), Parent = weatherBanner })

-- Daily button with a "ready" dot ------------------------------------------
local dailyWindow
local dailyButton = button({
	Size = UDim2.fromOffset(140, 42), -- left menu column, slot 3
	Position = UDim2.new(0, 10, 0.5, -224),
	BackgroundColor3 = Color3.fromRGB(240, 165, 40),
	Text = "📅 Daily",
	Parent = gui,
}, function()
	dailyWindow.Visible = not dailyWindow.Visible
end)
dailyButton:SetAttribute("SideMenu", true)
local readyDot = make("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -2, 0, -12), BackgroundColor3 = Color3.fromRGB(255, 50, 50), Visible = false, Parent = dailyButton }, { corner(9), outline(2, Color3.new(1, 1, 1)) })

-- Daily window -------------------------------------------------------------
dailyWindow = make("Frame", {
	Size = UDim2.fromOffset(560, 470),
	Position = UDim2.new(0.5, -280, 0.5, -235),
	BackgroundColor3 = Color3.fromRGB(60, 45, 30),
	Visible = false,
	Parent = gui,
}, { corner(16) })
window(dailyWindow, Color3.fromRGB(230, 150, 40))
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Daily Rewards", TextXAlignment = Enum.TextXAlignment.Left, Parent = dailyWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = dailyWindow }, function()
	dailyWindow.Visible = false
end)

local calendar = make("Frame", { Size = UDim2.new(1, -32, 0, 96), Position = UDim2.fromOffset(16, 56), BackgroundTransparency = 1, Parent = dailyWindow }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local claimButton = button({ Size = UDim2.new(1, -32, 0, 44), Position = UDim2.fromOffset(16, 158), BackgroundColor3 = Color3.fromRGB(80, 170, 80), Text = "Claim", Parent = dailyWindow }, function()
	Remotes.ClaimDaily:InvokeServer()
end)

text({ Size = UDim2.new(0.6, 0, 0, 28), Position = UDim2.fromOffset(16, 214), Text = "Today's Quests", TextXAlignment = Enum.TextXAlignment.Left, Parent = dailyWindow })
local resetLabel = text({ Size = UDim2.new(0.4, -32, 0, 20), Position = UDim2.new(0.6, 0, 0, 220), Text = "", TextColor3 = Color3.fromRGB(230, 210, 180), TextXAlignment = Enum.TextXAlignment.Right, Parent = dailyWindow })
local questList = make("Frame", { Size = UDim2.new(1, -32, 0, 190), Position = UDim2.fromOffset(16, 248), BackgroundTransparency = 1, Parent = dailyWindow }, {
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local bonusLabel = text({ Size = UDim2.new(1, -32, 0, 20), Position = UDim2.new(0, 16, 1, -28), Text = "", TextColor3 = Color3.fromRGB(255, 220, 120), Parent = dailyWindow })

local function clear(frame)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function render()
	local d = state and state.daily
	if not d then
		return
	end
	readyDot.Visible = d.canClaimLogin
	if d.canClaimLogin == false then
		for _, q in d.quests do
			if q.progress >= q.goal and not q.claimed then
				readyDot.Visible = true
			end
		end
	end

	clear(calendar)
	for i, reward in Daily.LoginRewards do
		local claimedAlready = i < d.loginIndex
		local isNext = i == d.loginIndex and d.canClaimLogin
		make("Frame", {
			Size = UDim2.fromOffset(68, 96),
			LayoutOrder = i,
			BackgroundColor3 = isNext and Color3.fromRGB(255, 215, 0) or (claimedAlready and Color3.fromRGB(80, 150, 80) or Color3.fromRGB(120, 92, 64)),
			Parent = calendar,
		}, {
			corner(12),
			gradient(isNext and 0.8 or 0.65),
			outline(isNext and 3 or 2, isNext and Color3.new(1, 1, 1) or (claimedAlready and Color3.fromRGB(150, 235, 130) or OUTLINE)),
			text({ Size = UDim2.new(1, -6, 0, 24), Position = UDim2.fromOffset(3, 4), Text = "Day " .. i, TextColor3 = isNext and Color3.new(0, 0, 0) or Color3.new(1, 1, 1) }),
			text({ Size = UDim2.new(1, -8, 0, 58), Position = UDim2.fromOffset(4, 32), Text = reward.label, TextWrapped = true, TextColor3 = isNext and Color3.new(0, 0, 0) or Color3.fromRGB(240, 230, 210) }),
		})
	end
	claimButton.Text = d.canClaimLogin and ("Claim Day %d reward"):format(d.loginIndex) or ("Next reward in " .. clock(d.resetsIn))
	claimButton.BackgroundColor3 = d.canClaimLogin and Color3.fromRGB(80, 185, 80) or Color3.fromRGB(125, 115, 105)

	clear(questList)
	for i, q in d.quests do
		local done = q.progress >= q.goal
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 56), LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(82, 60, 38), Parent = questList }, {
			corner(12),
			gradient(0.6),
			outline(2, done and Color3.fromRGB(150, 235, 130) or OUTLINE),
			text({ Size = UDim2.new(1, -150, 0, 24), Position = UDim2.fromOffset(10, 4), Text = q.text, TextXAlignment = Enum.TextXAlignment.Left }),
			make("Frame", { Size = UDim2.new(1, -150, 0, 14), Position = UDim2.fromOffset(10, 34), BackgroundColor3 = Color3.fromRGB(50, 38, 26) }, {
				corner(7),
				outline(1.5),
				make("Frame", { Size = UDim2.new(q.progress / q.goal, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(120, 230, 90) }, { corner(7), gradient(0.75) }),
			}),
		})
		local label = q.claimed and "Done!" or (done and ("Claim " .. q.reward) or ("%d/%d"):format(q.progress, q.goal))
		button({
			Size = UDim2.fromOffset(124, 40),
			Position = UDim2.new(1, -132, 0, 8),
			BackgroundColor3 = q.claimed and Color3.fromRGB(80, 150, 80) or (done and Color3.fromRGB(240, 165, 40) or Color3.fromRGB(120, 100, 82)),
			Text = label,
			Parent = row,
		}, function()
			if done and not q.claimed then
				Remotes.ClaimQuest:InvokeServer(i)
			end
		end)
	end
	bonusLabel.Text = d.bonusClaimed and "Bonus claimed! Come back tomorrow for new quests."
		or ("Finish all 3 for a bonus: " .. Daily.AllQuestsBonus.label)
	resetLabel.Text = "New quests in " .. clock(d.resetsIn)

	local w = state.weather
	weatherBanner.Visible = w and w.name ~= nil
	if w and w.name then
		local color = Color3.new(1, 1, 1)
		for _, info in Daily.Weathers do
			if info.name == w.name then
				color = info.color
			end
		end
		weatherTitle.Text = w.name
		weatherTitle.TextColor3 = color
		weatherSub.Text = w.text
	end
end

Remotes.StateChanged.OnClientEvent:Connect(function(newState)
	state = newState
	render()
end)

-- Tick the reset countdown.
task.spawn(function()
	while true do
		task.wait(30)
		if state and state.daily then
			state.daily.resetsIn -= 30
			resetLabel.Text = "New quests in " .. clock(state.daily.resetsIn)
			if not state.daily.canClaimLogin then
				claimButton.Text = "Next reward in " .. clock(state.daily.resetsIn)
			end
		end
	end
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
