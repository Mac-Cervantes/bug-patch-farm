-- The guide arrow: a big bouncing arrow over the next place to go, with a
-- glowing trail from the player to it. Only this player sees it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local marker = Instance.new("Part")
marker.Name = "GuideMarker"
marker.Anchored = true
marker.CanCollide = false
marker.CanQuery = false
marker.CanTouch = false
marker.Transparency = 1
marker.Size = Vector3.new(1, 1, 1)

local targetAttachment = Instance.new("Attachment")
targetAttachment.Parent = marker

local billboard = Instance.new("BillboardGui")
billboard.Size = UDim2.fromOffset(110, 150)
billboard.AlwaysOnTop = true
billboard.MaxDistance = 1000
billboard.Parent = marker

local arrow = Instance.new("TextLabel")
arrow.Size = UDim2.new(1, 0, 0, 100)
arrow.BackgroundTransparency = 1
arrow.Font = Enum.Font.FredokaOne
arrow.Text = "▼"
arrow.TextScaled = true
arrow.TextColor3 = Color3.fromRGB(255, 220, 0)
arrow.TextStrokeTransparency = 0
arrow.TextStrokeColor3 = Color3.fromRGB(120, 60, 0)
arrow.Parent = billboard

local distanceLabel = Instance.new("TextLabel")
distanceLabel.Size = UDim2.new(1, 0, 0, 36)
distanceLabel.Position = UDim2.fromOffset(0, -30)
distanceLabel.BackgroundTransparency = 1
distanceLabel.Font = Enum.Font.FredokaOne
distanceLabel.TextScaled = true
distanceLabel.TextColor3 = Color3.new(1, 1, 1)
distanceLabel.TextStrokeTransparency = 0.2
distanceLabel.Text = "GO HERE"
distanceLabel.Parent = billboard

local beam = Instance.new("Beam")
beam.Color = ColorSequence.new(Color3.fromRGB(255, 220, 0))
beam.Width0 = 1.2
beam.Width1 = 1.2
beam.FaceCamera = true
beam.LightEmission = 1
beam.Transparency = NumberSequence.new(0.35)
beam.Segments = 1
beam.Attachment1 = targetAttachment
beam.Parent = marker

local target = nil
local experienced = false
local idleFor = 0 -- seconds the player has been standing still
local helping = false -- an experienced player stood still, so the arrow is back
local IDLE_SECONDS = 8
local always = false -- urgent steps (bug attacks) show for everyone

local function attachToCharacter(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "GuideStart"
	attachment.Position = Vector3.new(0, -2.5, 0)
	attachment.Parent = root
	beam.Attachment0 = attachment
end
player.CharacterAdded:Connect(attachToCharacter)
if player.Character then
	task.spawn(attachToCharacter, player.Character)
end

local bossFight = false
Remotes.StateChanged.OnClientEvent:Connect(function(state)
	local guide = state.guide
	local newTarget = guide and guide.target or nil
	if helping and (not newTarget or not target or (newTarget - target).Magnitude > 1) then
		helping = false -- they did the step; hide again until they next stand still
		idleFor = 0
	end
	target = newTarget
	experienced = guide ~= nil and guide.experienced == true
	always = guide ~= nil and guide.always == true
	bossFight = state.boss ~= nil and state.boss.active == true
end)

local t = 0
RunService.RenderStepped:Connect(function(dt)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MoveDirection.Magnitude < 0.05 then
		idleFor += dt
	else
		idleFor = 0
	end
	if experienced and not helping and idleFor >= IDLE_SECONDS then
		helping = true
	end
	-- New players always get help. Experienced ones only after standing still.
	-- No farming hints while a boss is out: that is the thing to do.
	local visible = (always or helping or not experienced) and not bossFight
	if player:GetAttribute("GuideVisible") ~= visible then
		player:SetAttribute("GuideVisible", visible)
	end
	local show = visible and target ~= nil
	if (marker.Parent ~= nil) ~= show then
		marker.Parent = show and workspace or nil
	end
	if not show then
		return
	end
	t += dt
	marker.Position = target + Vector3.new(0, 0.6, 0)
	billboard.StudsOffset = Vector3.new(0, 7 + math.sin(t * 5) * 1.2, 0)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local distance = (root.Position - target).Magnitude
		local close = distance < 9
		beam.Enabled = not close
		distanceLabel.Text = close and "HERE!" or "GO HERE"
	end
end)
