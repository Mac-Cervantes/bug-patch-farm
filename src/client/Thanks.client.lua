-- The "Thanks!" button. It pops up for a few seconds after another player
-- helped you; tapping it sends them hearts and stars and a small bonus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ThanksOffer = Remotes:WaitForChild("ThanksOffer")
local SendThanks = Remotes:WaitForChild("SendThanks")

local gui = Instance.new("ScreenGui")
gui.Name = "ThanksHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local queue = {}
local showing = false

local function showNext()
	local offer = table.remove(queue, 1)
	if not offer then
		showing = false
		return
	end
	showing = true
	local button = Instance.new("TextButton")
	button.Size = UDim2.fromOffset(300, 74)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, 90)
	button.BackgroundColor3 = Color3.fromRGB(255, 90, 150)
	button.Text = ""
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 20)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = button
	local face = Instance.new("ImageLabel")
	face.Size = UDim2.fromOffset(58, 58)
	face.Position = UDim2.fromOffset(8, 8)
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(offer.userId)
	face.Parent = button
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = face
	local function line(text, y, height, color)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -82, 0, height)
		label.Position = UDim2.fromOffset(74, y)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = color
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = text
		label.Parent = button
	end
	line("💖 THANKS!", 6, 36, Color3.new(1, 1, 1))
	line(("%s %s"):format(offer.name, offer.why), 44, 22, Color3.fromRGB(255, 235, 245))

	local scale = Instance.new("UIScale")
	scale.Parent = button
	local camera = workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.6, 1)
	end
	TweenService:Create(button, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 1, -130) }):Play()

	local done = false
	local function close()
		if done then
			return
		end
		done = true
		button:Destroy()
		showNext()
	end
	button.Activated:Connect(function()
		if not done then
			SendThanks:FireServer(offer.id)
			close()
		end
	end)
	task.delay(8, close)
end

ThanksOffer.OnClientEvent:Connect(function(id, name, userId, why)
	table.insert(queue, { id = id, name = name, userId = userId, why = why })
	if not showing then
		showNext()
	end
end)
