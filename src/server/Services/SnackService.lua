-- Silly snacks (see shared/Snacks.lua): buy one for Coins, get a funny
-- looks-only effect on your own character for 3 minutes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Snacks = require(ReplicatedStorage.Shared.Snacks)

local SnackService = {}

local DataService, onChanged, notify
local active = {} -- [Player] = { name, untilTime, undo = function }

local function scaleValue(humanoid, name)
	local value = humanoid:FindFirstChild(name)
	return value and value:IsA("NumberValue") and value or nil
end

-- Each effect returns a function that takes it off again.
local EFFECTS = {}

EFFECTS["Ice Cream"] = function(_character, humanoid)
	local head = scaleValue(humanoid, "HeadScale")
	if not head then
		return function() end
	end
	local before = head.Value
	head.Value = before * 2.2
	return function()
		head.Value = before
	end
end

EFFECTS["Sour Lemon"] = function(_character, humanoid)
	local undo = {}
	for _, name in { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" } do
		local value = scaleValue(humanoid, name)
		if value then
			local before = value.Value
			value.Value = before * 0.5
			table.insert(undo, function()
				value.Value = before
			end)
		end
	end
	return function()
		for _, f in undo do
			f()
		end
	end
end

EFFECTS["Hot Pepper"] = function(character)
	local head = character:FindFirstChild("Head")
	if not head then
		return function() end
	end
	local mouth = Instance.new("Attachment")
	mouth.Name = "SnackFire"
	mouth.Position = Vector3.new(0, -0.2, -0.6)
	mouth.Parent = head
	local flame = Instance.new("ParticleEmitter")
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 60, 20))
	flame.LightEmission = 0.8
	flame.Size = NumberSequence.new(0.5, 1.4)
	flame.Transparency = NumberSequence.new(0.1, 1)
	flame.Lifetime = NumberRange.new(0.3, 0.5)
	flame.Speed = NumberRange.new(10, 14)
	flame.SpreadAngle = Vector2.new(12, 12)
	flame.Rate = 45
	flame.EmissionDirection = Enum.NormalId.Front
	flame.Parent = mouth
	return function()
		mouth:Destroy()
	end
end

EFFECTS["Bubble Gum"] = function(character, humanoid)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return function() end
	end
	-- A gentle upward push, so jumps hang in the air a little longer.
	local attachment = Instance.new("Attachment")
	attachment.Name = "SnackFloat"
	attachment.Parent = root
	local lift = Instance.new("VectorForce")
	lift.Attachment0 = attachment
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	local mass = 0
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			mass += part:GetMass()
		end
	end
	lift.Force = Vector3.new(0, mass * workspace.Gravity * 0.45, 0)
	lift.Parent = attachment
	local head = character:FindFirstChild("Head")
	local bubble
	if head then
		bubble = Instance.new("Part")
		bubble.Name = "SnackBubble"
		bubble.Shape = Enum.PartType.Ball
		bubble.Size = Vector3.new(1.1, 1.1, 1.1)
		bubble.Color = Color3.fromRGB(255, 130, 200)
		bubble.Material = Enum.Material.Glass
		bubble.Transparency = 0.35
		bubble.Massless = true
		bubble.CanCollide = false
		bubble.CanQuery = false
		bubble.CFrame = head.CFrame * CFrame.new(0, -0.15, -0.95)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, bubble
		weld.Parent = bubble
		bubble.Parent = character
	end
	local _ = humanoid
	return function()
		attachment:Destroy()
		if bubble then
			bubble:Destroy()
		end
	end
end

EFFECTS["Rainbow Cookie"] = function(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return function() end
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "SnackTrailTop"
	a0.Position = Vector3.new(0, 1.4, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Name = "SnackTrailBottom"
	a1.Position = Vector3.new(0, -1.8, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 1.2
	trail.LightEmission = 0.6
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 220, 110)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 100, 255)),
	})
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = root
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = Color3.fromRGB(255, 240, 150)
	sparkles.Parent = root
	return function()
		a0:Destroy()
		a1:Destroy()
		trail:Destroy()
		sparkles:Destroy()
	end
end

local function clear(player)
	local current = active[player]
	if current then
		active[player] = nil
		pcall(current.undo)
	end
end

function SnackService.buy(player, name)
	local data = DataService.get(player)
	local snack = typeof(name) == "string" and Snacks.ByName[name] or nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not snack or not humanoid or humanoid.Health <= 0 then
		return
	end
	if data.coins < snack.cost then
		notify(player, ("%s costs %d Coins."):format(snack.name, snack.cost), Color3.fromRGB(255, 120, 120))
		return
	end
	data.coins -= snack.cost
	clear(player)
	local ok, undo = pcall(EFFECTS[snack.name], character, humanoid)
	if not ok or typeof(undo) ~= "function" then
		warn("[SnackService] effect failed:", undo)
		data.coins += snack.cost -- nothing happened, so it is free
		onChanged(player)
		return
	end
	local entry = { name = snack.name, untilTime = os.time() + Snacks.Seconds, undo = undo }
	active[player] = entry
	notify(player, ("%s Yum! %s for %d minutes."):format(snack.icon, snack.effect, Snacks.Seconds // 60), Color3.fromRGB(255, 200, 120), true)
	task.delay(Snacks.Seconds, function()
		if active[player] == entry then
			clear(player)
			if player.Parent then
				onChanged(player)
			end
		end
	end)
	onChanged(player)
end

function SnackService.view(player)
	local current = active[player]
	return current and { name = current.name, untilTime = current.untilTime } or nil
end

function SnackService.addPlayer(player)
	-- A new body has no effect on it.
	player.CharacterAdded:Connect(function()
		active[player] = nil
	end)
end

function SnackService.removePlayer(player)
	active[player] = nil
end

function SnackService.start(deps)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
end

return SnackService
