-- "Having fun? Tap 👍 on the game page!" The server decides when (after a
-- win, once a day at most). It only asks; nothing is given for liking.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local RatePrompt = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RatePrompt")

local gui = Instance.new("ScreenGui")
gui.Name = "RatingHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 19
gui.Parent = player:WaitForChild("PlayerGui")

local current

local function show()
	if current then
		return
	end
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(330, 84)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, -110)
	card.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
	card.Parent = gui
	current = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 20)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local camera = workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.6, 1)
	end

	local thumb = Instance.new("TextLabel")
	thumb.Size = UDim2.fromOffset(64, 64)
	thumb.Position = UDim2.fromOffset(10, 10)
	thumb.BackgroundTransparency = 1
	thumb.Font = Enum.Font.FredokaOne
	thumb.TextScaled = true
	thumb.Text = "👍"
	thumb.Parent = card
	local function line(text, y, height, color)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -130, 0, height)
		label.Position = UDim2.fromOffset(80, y)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = color
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = text
		label.Parent = card
	end
	line("Having fun?", 8, 36, Color3.new(1, 1, 1))
	line("Tap 👍 on the game page!", 46, 26, Color3.fromRGB(225, 255, 230))

	local closeButton = Instance.new("TextButton")
	closeButton.Size = UDim2.fromOffset(40, 40)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -8, 0, 8)
	closeButton.BackgroundColor3 = Color3.fromRGB(35, 110, 60)
	closeButton.Font = Enum.Font.FredokaOne
	closeButton.TextScaled = true
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.Text = "X"
	closeButton.Parent = card
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = closeButton

	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()

	local function close()
		if current ~= card then
			return
		end
		current = nil
		card:Destroy()
	end
	closeButton.Activated:Connect(close)
	task.delay(12, close)
end

RatePrompt.OnClientEvent:Connect(show)
