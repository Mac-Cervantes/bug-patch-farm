-- Player HUD: coins, backpack, seed hotbar, Seed Shop window and toasts.
-- Built in code so it works with no Studio UI assets. Restyle freely later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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
	return make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(30, 30, 30), Transparency = 0.3 })
end

local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	return make("TextLabel", props)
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
	BackgroundTransparency = 0.35,
	Parent = gui,
}, { corner(17) })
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
	Size = UDim2.fromOffset(110, 44),
	Position = UDim2.new(0, 10, 0.5, -22),
	BackgroundColor3 = Color3.fromRGB(80, 160, 80),
	Font = Enum.Font.FredokaOne,
	Text = "My Garden",
	TextScaled = true,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = gui,
}, { corner(), stroke() })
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
corner(10).Parent = goalLabel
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
				corner(10),
				make("UIStroke", { Thickness = selected and 4 or 2, Color = Seeds.RarityColors[info.rarity] }),
				make("Frame", { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0.5, -15, 0, 6), BackgroundColor3 = info.color }, { corner(15) }),
				text({ Size = UDim2.new(1, -6, 0, 18), Position = UDim2.new(0, 3, 0, 38), Text = name, TextColor3 = selected and Color3.new(0, 0, 0) or Color3.new(1, 1, 1) }),
				text({ Size = UDim2.new(1, -6, 0, 16), Position = UDim2.new(0, 3, 0, 56), Text = "x" .. count, TextColor3 = selected and Color3.new(0, 0, 0) or Color3.fromRGB(200, 200, 200) }),
			})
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
text({ Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Seed Shop", TextXAlignment = Enum.TextXAlignment.Left, Parent = shop })
local restockLabel = text({ Size = UDim2.new(1, -32, 0, 22), Position = UDim2.fromOffset(16, 48), Text = "", TextColor3 = Color3.fromRGB(200, 230, 200), TextXAlignment = Enum.TextXAlignment.Left, Parent = shop })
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
}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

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
			Size = UDim2.new(1, -8, 0, 56),
			LayoutOrder = order,
			BackgroundColor3 = Color3.fromRGB(25, 40, 25),
			Parent = shopList,
		}, {
			corner(10),
			make("UIStroke", { Thickness = 2, Color = Seeds.RarityColors[info.rarity] }),
			make("Frame", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = info.color }, { corner(18) }),
			text({ Size = UDim2.new(0, 200, 0, 26), Position = UDim2.fromOffset(56, 4), Text = item.name, TextXAlignment = Enum.TextXAlignment.Left }),
			text({ Size = UDim2.new(0, 200, 0, 20), Position = UDim2.fromOffset(56, 30), Text = ("%s  |  %d left"):format(info.rarity, item.left), TextColor3 = Seeds.RarityColors[info.rarity], TextXAlignment = Enum.TextXAlignment.Left }),
		})
		local canBuy = item.left > 0 and state.coins >= info.cost
		local buy = make("TextButton", {
			Size = UDim2.fromOffset(130, 40),
			Position = UDim2.new(1, -140, 0, 8),
			BackgroundColor3 = canBuy and Color3.fromRGB(80, 170, 80) or Color3.fromRGB(90, 90, 90),
			Font = Enum.Font.FredokaOne,
			Text = item.left > 0 and (short(info.cost) .. " Coins") or "Sold out",
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			Parent = row,
		}, { corner(8) })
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
	local label = text({
		Size = UDim2.new(1, 0, 0, big and 40 or 28),
		LayoutOrder = toastCount,
		Text = message,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.2,
		Parent = toastHolder,
	})
	task.delay(big and 5 or 3, function()
		TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.5)
		showing[message] = nil
		label:Destroy()
	end)
end

-- Wiring ----------------------------------------------------------------
local function render()
	if not state then
		return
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
