-- Tap to send thanks. When the server sees one player really help another
-- (defending their garden, a Wilds rescue, paying for the Guardian Robot or
-- a Server Party, leading a boss fight) the helped player gets a "Thanks!"
-- button for a few seconds. Tapping it sends hearts and stars to the helper
-- and gives the helper a small Coin bonus.
--
-- It cannot be farmed: an offer only exists after real help, each offer can
-- be used once, the same pair gets one offer a minute at most, and the Coin
-- bonus stops after a daily cap (the hearts still fly).

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local ThanksService = {}

local DataService, onChanged, notify
local offerRemote
local folder
local offers = {} -- [receiver] = { [id] = { helper = Player, expires = os.clock() } }
local lastPair = {} -- [receiver] = { [helper] = os.clock() }
local nextId = 0

local OFFER_SECONDS = 20
local PAIR_COOLDOWN = 60
local DAILY_BONUSES = 10
local BONUS_BASE, BONUS_PER_LEVEL = 25, 5

function ThanksService.offer(receiver, helper, why)
	if not receiver or not helper or receiver == helper or not receiver.Parent or not helper.Parent then
		return
	end
	lastPair[receiver] = lastPair[receiver] or {}
	local last = lastPair[receiver][helper]
	if last and os.clock() - last < PAIR_COOLDOWN then
		return
	end
	lastPair[receiver][helper] = os.clock()
	nextId += 1
	offers[receiver] = offers[receiver] or {}
	offers[receiver][nextId] = { helper = helper, expires = os.clock() + OFFER_SECONDS }
	offerRemote:FireClient(receiver, nextId, helper.DisplayName, helper.UserId, why)
end

local function fly(from, to)
	local pink, gold = Color3.fromRGB(255, 90, 150), Color3.fromRGB(255, 220, 60)
	for i = 1, 10 do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.Color = i % 2 == 0 and pink or gold
		p.Size = Vector3.new(0.9, 0.9, 0.9)
		p.Position = from.Position + Vector3.new(0, 3, 0)
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(2.2, 2.2)
		gui.AlwaysOnTop = true
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Text = i % 2 == 0 and "💖" or "⭐"
		label.Parent = gui
		gui.Parent = p
		p.Transparency = 1
		p.Parent = folder
		task.delay(i * 0.08, function()
			if not to.Parent then
				return
			end
			local target = to.Position + Vector3.new(math.random(-2, 2), 3 + math.random() * 2, math.random(-2, 2))
			TweenService:Create(p, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Position = target }):Play()
		end)
		Debris:AddItem(p, 2.2)
	end
	local chime = Instance.new("Sound")
	chime.SoundId = "rbxassetid://9116394545" -- Magic Glows chime (ProSoundEffects), checked for the Audio script
	chime.Volume = 0.8
	chime.Parent = to
	chime:Play()
	Debris:AddItem(chime, 4)
end

-- The helped player tapped the button.
function ThanksService.send(receiver, id)
	local mine = offers[receiver]
	local offer = mine and typeof(id) == "number" and mine[id] or nil
	if not offer then
		return
	end
	mine[id] = nil
	local helper = offer.helper
	if os.clock() > offer.expires or not helper.Parent then
		return
	end
	local data = DataService.get(helper)
	if not data then
		return
	end
	data.thanks = (data.thanks or 0) + 1
	local today = os.date("!%Y-%m-%d")
	if not data.thanksDay or data.thanksDay.day ~= today then
		data.thanksDay = { day = today, count = 0 }
	end
	local bonus = 0
	if data.thanksDay.count < DAILY_BONUSES then
		data.thanksDay.count += 1
		bonus = BONUS_BASE + BONUS_PER_LEVEL * (data.level or 1)
		data.coins += bonus
	end
	local text = bonus > 0 and ("%s says THANKS! +%d Coins  (%d thanks so far)"):format(receiver.DisplayName, bonus, data.thanks) or ("%s says THANKS!  (%d thanks so far)"):format(receiver.DisplayName, data.thanks)
	notify(helper, "💖 " .. text, Color3.fromRGB(255, 150, 200), true)
	local from = receiver.Character and receiver.Character:FindFirstChild("HumanoidRootPart")
	local to = helper.Character and helper.Character:FindFirstChild("HumanoidRootPart")
	if from and to then
		fly(from, to)
	end
	onChanged(helper)
end

function ThanksService.removePlayer(player)
	offers[player] = nil
	lastPair[player] = nil
	for _, pairs in lastPair do
		pairs[player] = nil
	end
end

function ThanksService.start(deps, remote)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	offerRemote = remote
	folder = Instance.new("Folder")
	folder.Name = "Thanks"
	folder.Parent = workspace
end

return ThanksService
