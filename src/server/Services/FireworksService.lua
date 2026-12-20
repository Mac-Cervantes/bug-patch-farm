-- Fireworks: looks-only party items. A player sets one off and a burst of
-- rockets goes up over their head for everyone to see.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local FireworksService = {}

local DataService, onChanged, notify
local folder
local lastLaunch = {}
local rng = Random.new()

local COLORS = { Color3.fromRGB(255, 70, 90), Color3.fromRGB(255, 200, 40), Color3.fromRGB(70, 210, 110), Color3.fromRGB(70, 150, 255), Color3.fromRGB(200, 90, 255), Color3.fromRGB(255, 255, 255) }

local function rocket(from)
	local color = COLORS[rng:NextInteger(1, #COLORS)]
	local shell = Instance.new("Part")
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.Shape = Enum.PartType.Ball
	shell.Size = Vector3.new(1, 1, 1)
	shell.Material = Enum.Material.Neon
	shell.Color = color
	shell.Position = from
	shell.Parent = folder
	local peak = from + Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(38, 55), rng:NextNumber(-12, 12))
	local rise = TweenService:Create(shell, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = peak })
	rise:Play()
	rise.Completed:Connect(function()
		shell.Transparency = 1
		local burst = Instance.new("ParticleEmitter")
		burst.Enabled = false
		burst.Color = ColorSequence.new(color)
		burst.LightEmission = 1
		burst.Size = NumberSequence.new(0.9, 0)
		burst.Lifetime = NumberRange.new(1, 1.6)
		burst.Speed = NumberRange.new(18, 32)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Acceleration = Vector3.new(0, -14, 0)
		burst.Drag = 1.5
		burst.Parent = shell
		burst:Emit(70)
		local flash = Instance.new("PointLight")
		flash.Color = color
		flash.Range = 60
		flash.Brightness = 4
		flash.Parent = shell
		Debris:AddItem(flash, 0.3)
		local pop = Instance.new("Sound")
		pop.SoundId = "rbxassetid://15675055424" -- Roblox_UI_Cute_Pop (Roblox), checked for the Audio script
		pop.Volume = 1.2
		pop.PlaybackSpeed = 0.5
		pop.RollOffMaxDistance = 250
		pop.Parent = shell
		pop:Play()
		Debris:AddItem(shell, 2.2)
	end)
end

function FireworksService.grant(player, count)
	local data = DataService.get(player)
	if not data then
		error("no data")
	end
	data.fireworks = (data.fireworks or 0) + count
	notify(player, ("You got %d fireworks! Set them off from the Shop."):format(count), Color3.fromRGB(255, 200, 40), true)
	onChanged(player)
end

function FireworksService.launch(player)
	local data = DataService.get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not data or not root or (data.fireworks or 0) <= 0 then
		return
	end
	if lastLaunch[player] and os.clock() - lastLaunch[player] < 1.5 then
		return
	end
	lastLaunch[player] = os.clock()
	data.fireworks -= 1
	local from = root.Position
	for i = 1, 6 do
		task.delay((i - 1) * 0.25, rocket, from + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)))
	end
	onChanged(player)
end

function FireworksService.count(player)
	local data = DataService.get(player)
	return data and data.fireworks or 0
end

function FireworksService.removePlayer(player)
	lastLaunch[player] = nil
end

function FireworksService.start(deps)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	folder = Instance.new("Folder")
	folder.Name = "Fireworks"
	folder.Parent = workspace
end

return FireworksService
