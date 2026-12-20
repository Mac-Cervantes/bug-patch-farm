-- "Start next to a friend": shown when you join a server a friend is already
-- on. One face button per friend with a free garden beside theirs, plus
-- Anywhere. No tap before the timer ends means the first friend.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ChooseGarden = Remotes:WaitForChild("ChooseGarden")
local GardenChosen = Remotes:WaitForChild("GardenChosen")

local function label(props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	for k, v in props do
		l[k] = v
	end
	return l
end

ChooseGarden.OnClientEvent:Connect(function(options, seconds)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GardenPick"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50

	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.Parent = gui

	local title = label({ Size = UDim2.new(0.9, 0, 0, 46), Position = UDim2.new(0.05, 0, 0.5, -150), Text = "Start next to a friend?", TextColor3 = Color3.fromRGB(255, 225, 90), Parent = shade })
	local timer = label({ Size = UDim2.new(0.9, 0, 0, 24), Position = UDim2.new(0.05, 0, 0.5, 118), Text = "", Parent = shade })

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 170)
	row.Position = UDim2.new(0, 0, 0.5, -90)
	row.BackgroundTransparency = 1
	row.Parent = shade
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 14)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	local open = true
	local function choose(userId)
		if not open then
			return
		end
		open = false
		GardenChosen:FireServer(userId)
		gui:Destroy()
	end

	local function card(order, text, color, image, userId)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(124, 160)
		b.LayoutOrder = order
		b.BackgroundColor3 = color
		b.Text = ""
		b.AutoButtonColor = true
		b.Parent = row
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 16)
		corner.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Parent = b
		if image then
			local face = Instance.new("ImageLabel")
			face.Size = UDim2.fromOffset(100, 100)
			face.Position = UDim2.new(0.5, -50, 0, 10)
			face.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			face.Image = image
			face.Parent = b
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(1, 0)
			round.Parent = face
		else
			label({ Size = UDim2.fromOffset(100, 100), Position = UDim2.new(0.5, -50, 0, 10), Text = "🎲", Parent = b })
		end
		label({ Size = UDim2.new(1, -10, 0, 34), Position = UDim2.new(0, 5, 1, -42), Text = text, Parent = b })
		b.Activated:Connect(function()
			choose(userId)
		end)
	end

	for i, option in options do
		if i <= 4 then
			card(i, option.name, Color3.fromRGB(70, 180, 90), ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(option.userId), option.userId)
		end
	end
	card(10, "Anywhere", Color3.fromRGB(90, 100, 130), nil, 0)

	-- Fit phones: shrink if the cards are wider than the screen.
	local scale = Instance.new("UIScale")
	scale.Parent = row
	local camera = workspace.CurrentCamera
	local count = math.min(#options, 4) + 1
	if camera then
		scale.Scale = math.clamp(camera.ViewportSize.X / (count * 138 + 20), 0.5, 1)
	end
	title.ZIndex = 2

	gui.Parent = player:WaitForChild("PlayerGui")
	local left = seconds or 15
	while open and left > 0 do
		timer.Text = tostring(math.ceil(left))
		left -= task.wait(0.25)
	end
	if open then
		open = false
		gui:Destroy() -- the server picks the first friend
	end
end)
