-- Music and sound effects.
-- Music: licensed APM tracks from Roblox's audio library (free to use in
-- Roblox experiences). Effects: sounds built into the Roblox client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local MUSIC_VOLUME = 0.3

local function sound(name, id, volume, looped)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = volume
	s.Looped = looped or false
	s.Parent = SoundService
	return s
end

local calm = sound("CalmMusic", "rbxassetid://1837879082", MUSIC_VOLUME, true) -- "Paradise Falls"
local battle = sound("BattleMusic", "rbxassetid://1839465913", 0, true) -- "Battle Action"
local sfx = {
	coins = sound("Coins", "rbxasset://sounds/electronicpingshort.wav", 0.5),
	splat = sound("Splat", "rbxasset://sounds/splat.wav", 0.5),
	win = sound("Win", "rbxasset://sounds/victory.wav", 0.6),
	alarm = sound("Alarm", "rbxasset://sounds/bass.wav", 0.7),
	click = sound("Click", "rbxasset://sounds/button.wav", 0.4),
}

local muted = false
local inBattle = false

local function fade(s, volume)
	TweenService:Create(s, TweenInfo.new(1), { Volume = volume }):Play()
end

local function applyMusic()
	fade(calm, (muted or inBattle) and 0 or MUSIC_VOLUME)
	fade(battle, (not muted and inBattle) and MUSIC_VOLUME + 0.1 or 0)
end

calm:Play()
battle:Play()

-- Music on/off button, top left under the Roblox menu.
local gui = Instance.new("ScreenGui")
gui.Name = "AudioHud"
gui.ResetOnSpawn = false
local toggle = Instance.new("TextButton")
toggle.Size = UDim2.fromOffset(110, 36)
toggle.Position = UDim2.new(0, 10, 0.5, -70)
toggle.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
toggle.Font = Enum.Font.FredokaOne
toggle.TextScaled = true
toggle.TextColor3 = Color3.new(1, 1, 1)
toggle.Text = "Music: On"
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = toggle
toggle.Parent = gui
toggle.Activated:Connect(function()
	muted = not muted
	toggle.Text = muted and "Music: Off" or "Music: On"
	applyMusic()
end)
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

local last = nil
Remotes.StateChanged.OnClientEvent:Connect(function(state)
	local swarm = state.swarm or { active = false, bugs = 0 }
	if last then
		if state.coins > last.coins then
			sfx.coins:Play()
		end
		if swarm.bugs < last.bugs then
			sfx.splat:Play()
		end
		if swarm.active and not last.active then
			sfx.alarm:Play()
		elseif last.active and not swarm.active then
			sfx.win:Play()
		end
	end
	if swarm.active ~= inBattle then
		inBattle = swarm.active
		applyMusic()
	end
	last = { coins = state.coins, bugs = swarm.bugs, active = swarm.active }
end)
