-- Emoji bubbles over players' heads (see shared/Emotes.lua). Dances are
-- played by each player's own device; this only checks and shows emojis.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Emotes = require(ReplicatedStorage.Shared.Emotes)

local EmoteService = {}

local DataService
local last = {}

function EmoteService.unlocked(player)
	local data = DataService.get(player)
	local beatBoss = false
	if data and data.bossWins then
		beatBoss = next(data.bossWins) ~= nil
	end
	return { level10 = data ~= nil and (data.level or 1) >= 10, boss = beatBoss }
end

function EmoteService.show(player, index)
	local emoji = typeof(index) == "number" and Emotes.Emojis[index] or nil
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not emoji or not head then
		return
	end
	if last[player] and os.clock() - last[player] < 1.5 then
		return
	end
	if emoji.need and not EmoteService.unlocked(player)[emoji.need] then
		return
	end
	last[player] = os.clock()
	local old = head:FindFirstChild("EmojiBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "EmojiBubble"
	gui.Size = UDim2.fromScale(3.2, 3.2)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = emoji.icon
	label.Parent = gui
	gui.Parent = head
	TweenService:Create(gui, TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 5.5, 0) }):Play()
	Debris:AddItem(gui, 2.6)
end

function EmoteService.removePlayer(player)
	last[player] = nil
end

function EmoteService.start(deps)
	DataService = deps.DataService
end

return EmoteService
