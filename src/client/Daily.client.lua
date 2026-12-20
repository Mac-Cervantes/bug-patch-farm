-- Daily menu (login calendar + quests) and the weather banner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	local b = make("TextButton", props, { corner(8) })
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
}, { corner(12) })
local weatherTitle = text({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 4), Text = "", Parent = weatherBanner })
local weatherSub = text({ Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 32), Text = "", TextColor3 = Color3.fromRGB(210, 220, 255), Parent = weatherBanner })

-- Daily button with a "ready" dot ------------------------------------------
local dailyWindow
local dailyButton = button({
	Size = UDim2.fromOffset(110, 44),
	Position = UDim2.new(0, 10, 0.5, 82),
	BackgroundColor3 = Color3.fromRGB(230, 160, 40),
	Text = "Daily",
	Parent = gui,
}, function()
	dailyWindow.Visible = not dailyWindow.Visible
end)
local readyDot = make("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -10, 0, -8), BackgroundColor3 = Color3.fromRGB(255, 50, 50), Visible = false, Parent = dailyButton }, { corner(9) })

-- Daily window -------------------------------------------------------------
dailyWindow = make("Frame", {
	Size = UDim2.fromOffset(560, 470),
	Position = UDim2.new(0.5, -280, 0.5, -235),
	BackgroundColor3 = Color3.fromRGB(60, 45, 30),
	Visible = false,
	Parent = gui,
}, { corner(16) })
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Daily Rewards", TextXAlignment = Enum.TextXAlignment.Left, Parent = dailyWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = dailyWindow }, function()
	dailyWindow.Visible = false
end)

local calendar = make("Frame", { Size = UDim2.new(1, -32, 0, 96), Position = UDim2.fromOffset(16, 54), BackgroundTransparency = 1, Parent = dailyWindow }, {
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
			BackgroundColor3 = isNext and Color3.fromRGB(255, 215, 0) or (claimedAlready and Color3.fromRGB(70, 120, 70) or Color3.fromRGB(90, 70, 50)),
			Parent = calendar,
		}, {
			corner(10),
			text({ Size = UDim2.new(1, -6, 0, 22), Position = UDim2.fromOffset(3, 4), Text = "Day " .. i, TextColor3 = isNext and Color3.new(0, 0, 0) or Color3.new(1, 1, 1) }),
			text({ Size = UDim2.new(1, -6, 0, 52), Position = UDim2.fromOffset(3, 30), Text = reward.label, TextWrapped = true, TextColor3 = isNext and Color3.new(0, 0, 0) or Color3.fromRGB(240, 230, 210) }),
		})
	end
	claimButton.Text = d.canClaimLogin and ("Claim Day %d reward"):format(d.loginIndex) or ("Next reward in " .. clock(d.resetsIn))
	claimButton.BackgroundColor3 = d.canClaimLogin and Color3.fromRGB(80, 170, 80) or Color3.fromRGB(110, 100, 90)

	clear(questList)
	for i, q in d.quests do
		local done = q.progress >= q.goal
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 56), LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(45, 32, 20), Parent = questList }, {
			corner(10),
			text({ Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(10, 5), Text = q.text, TextXAlignment = Enum.TextXAlignment.Left }),
			make("Frame", { Size = UDim2.new(1, -150, 0, 14), Position = UDim2.fromOffset(10, 34), BackgroundColor3 = Color3.fromRGB(80, 65, 50) }, {
				corner(7),
				make("Frame", { Size = UDim2.new(q.progress / q.goal, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(120, 220, 90) }, { corner(7) }),
			}),
		})
		local label = q.claimed and "Done!" or (done and ("Claim " .. q.reward) or ("%d/%d"):format(q.progress, q.goal))
		button({
			Size = UDim2.fromOffset(124, 40),
			Position = UDim2.new(1, -132, 0, 8),
			BackgroundColor3 = q.claimed and Color3.fromRGB(70, 120, 70) or (done and Color3.fromRGB(230, 160, 40) or Color3.fromRGB(90, 75, 60)),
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
