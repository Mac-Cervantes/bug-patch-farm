-- The Dance button: a small panel of dances (the character performs them)
-- and emoji bubbles (they pop up over your head for everyone to see).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Emotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Emotes"))
local ShowEmoji = Remotes:WaitForChild("ShowEmoji")

local state
local gui = Instance.new("ScreenGui")
gui.Name = "EmoteHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5

local function round(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local toggle = Instance.new("TextButton")
toggle.Size = UDim2.fromOffset(140, 42) -- left menu column, slot 7
toggle.Position = UDim2.new(0, 10, 0.5, -32)
toggle.BackgroundColor3 = Color3.fromRGB(235, 90, 160)
toggle.Font = Enum.Font.FredokaOne
toggle.TextScaled = true
toggle.TextColor3 = Color3.new(1, 1, 1)
toggle.Text = "💃 Dance"
toggle:SetAttribute("SideMenu", true)
toggle.Parent = gui
round(toggle, 12)

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(236, 232)
panel.Position = UDim2.new(0, 160, 0.5, -46)
panel.BackgroundColor3 = Color3.fromRGB(60, 35, 70)
panel.Visible = false
panel.Parent = gui
round(panel, 16)
local stroke = Instance.new("UIStroke")
stroke.Thickness = 3
stroke.Color = Color3.fromRGB(255, 150, 210)
stroke.Parent = panel

local function tile(icon, column, row, onTap)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(50, 50)
	b.Position = UDim2.fromOffset(8 + column * 56, 8 + row * 56)
	b.BackgroundColor3 = Color3.fromRGB(95, 60, 110)
	b.TextScaled = true
	b.Text = icon
	b.Parent = panel
	round(b, 12)
	b.Activated:Connect(onTap)
	return b
end

-- Dances: two rows of three, then the emojis.
for i, dance in Emotes.Dances do
	tile(dance.icon, (i - 1) % 4, (i - 1) // 4, function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			pcall(function()
				humanoid:PlayEmote(dance.emote)
			end)
		end
		panel.Visible = false
	end)
end
local emojiTiles = {}
for i, emoji in Emotes.Emojis do
	local b = tile(emoji.icon, (i - 1) % 4, 2 + (i - 1) // 4, function()
		ShowEmoji:FireServer(i)
		panel.Visible = false
	end)
	emojiTiles[i] = b
end

local function render()
	local unlocked = state and state.emotes or {}
	for i, emoji in Emotes.Emojis do
		local open = not emoji.need or unlocked[emoji.need] == true
		emojiTiles[i].Text = open and emoji.icon or "🔒"
		emojiTiles[i].BackgroundColor3 = open and Color3.fromRGB(95, 60, 110) or Color3.fromRGB(60, 60, 60)
	end
end

toggle.Activated:Connect(function()
	panel.Visible = not panel.Visible
	render()
end)

Remotes:WaitForChild("StateChanged").OnClientEvent:Connect(function(newState)
	state = newState
	if panel.Visible then
		render()
	end
end)

-- Shrink on small screens, like the other HUDs.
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
