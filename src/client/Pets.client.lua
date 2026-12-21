-- Pet UI: egg odds window with hatch animation, and the pet inventory.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared:WaitForChild("Pets"))
local Powers = require(Shared:WaitForChild("Powers"))
local Seeds = require(Shared:WaitForChild("Seeds"))
local Abilities = require(Shared:WaitForChild("Abilities"))
local MarketplaceService = game:GetService("MarketplaceService")
local Products = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Products"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local state = nil
local currentEgg = nil
local hatching = false
local openPicker -- defined below

local function make(class, props, children)
	local inst = Instance.new(class)
	for k, v in props do
		inst[k] = v
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	return inst
end
local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 12) })
end
-- Dark outline colour shared by buttons, windows and big text.
local OUTLINE = Color3.fromRGB(24, 20, 34)
-- Outline bright text so it reads over the 3D world. Tiny or dark text is left alone.
local function textOutline(label)
	local c = label.TextColor3
	if c.R * 0.3 + c.G * 0.59 + c.B * 0.11 < 0.45 then
		return
	end
	local h = label.Size.Y.Offset
	if h > 0 and h < 16 then
		return
	end
	make("UIStroke", { Name = "TextStroke", Thickness = (h <= 0 or h < 30) and 1.5 or 2, Color = OUTLINE, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
end
local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	local label = make("TextLabel", props)
	textOutline(label)
	return label
end

-- Style kit: one look for every menu (the same block is in each HUD script).
-- Top-lighter gradient for backgrounds and buttons.
local function gradient(dark)
	dark = dark or 0.72
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(dark, dark, dark)) })
end
-- Thick outline around a frame or button.
local function outline(thickness, color)
	return make("UIStroke", { Thickness = thickness or 2.5, Color = color or OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
-- Re-anchor to the middle (same place on screen) so scale animations grow
-- from the centre. Skipped inside list layouts, which place things themselves.
local function centre(obj)
	if obj.AnchorPoint ~= Vector2.new(0, 0) then
		return
	end
	local parent = obj.Parent
	if parent and parent:FindFirstChildOfClass("UIListLayout") then
		return
	end
	local s, p = obj.Size, obj.Position
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	obj.Position = UDim2.new(p.X.Scale + s.X.Scale / 2, p.X.Offset + math.floor(s.X.Offset / 2), p.Y.Scale + s.Y.Scale / 2, p.Y.Offset + math.floor(s.Y.Offset / 2))
end
-- Squish a little while pressed, bounce back on release. Never blocks input.
local PRESS_DOWN = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PRESS_UP = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local function press(b, amount)
	local scale = make("UIScale", { Name = "PressScale", Parent = b })
	local function up()
		TweenService:Create(scale, PRESS_UP, { Scale = 1 }):Play()
	end
	b.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		TweenService:Create(scale, PRESS_DOWN, { Scale = amount or 0.92 }):Play()
		-- A finger that slides off the button still lets it bounce back.
		local conn
		conn = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				conn:Disconnect()
				up()
			end
		end)
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			up()
		end
	end)
	b.MouseLeave:Connect(up)
end
-- Gradient, dark outline, outlined text, padding and the press animation.
-- A button whose text is "X" becomes the round red close button.
local function styleButton(b)
	local isClose = b.Text == "X"
	local c = b:FindFirstChildOfClass("UICorner") or corner(10)
	c.Parent = b
	if isClose then
		c.CornerRadius = UDim.new(1, 0)
		b.BackgroundColor3 = Color3.fromRGB(235, 65, 65)
	end
	gradient().Parent = b
	if not b:FindFirstChildOfClass("UIStroke") then
		outline(2.5, isClose and Color3.new(1, 1, 1) or OUTLINE).Parent = b
	end
	make("UIStroke", { Name = "TextStroke", Thickness = 1.5, Color = OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = b })
	local big = b.Size.Y.Offset >= 40 and (b.Size.X.Scale > 0 or b.Size.X.Offset >= 100)
	local px, py = big and 8 or 4, big and 4 or 3
	if isClose then
		px, py = 6, 5
	end
	make("UIPadding", { PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px), PaddingTop = UDim.new(0, py), PaddingBottom = UDim.new(0, py), Parent = b })
	centre(b)
	press(b)
end
-- Window look: gradient, outline, coloured title bar, drop shadow, pop-in.
local POP = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local function window(frame, barColor, barHeight)
	centre(frame)
	gradient(0.62).Parent = frame
	if not frame:FindFirstChildOfClass("UIStroke") then
		outline(3).Parent = frame
	end
	make("Frame", {
		Name = "TitleBar",
		Size = UDim2.new(1, -12, 0, barHeight or 44),
		Position = UDim2.fromOffset(6, 6),
		BackgroundColor3 = barColor,
		ZIndex = frame.ZIndex,
		Parent = frame,
	}, { corner(12), gradient(0.7) })
	local shadow = make("Frame", {
		Name = "Shadow",
		AnchorPoint = frame.AnchorPoint,
		Size = frame.Size,
		Position = frame.Position + UDim2.fromOffset(5, 8),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		ZIndex = frame.ZIndex - 1,
		Visible = frame.Visible,
		Parent = frame.Parent,
	}, { corner(18) })
	local scale = make("UIScale", { Name = "PopScale", Parent = frame })
	local shadowScale = make("UIScale", { Parent = shadow })
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		shadow.Visible = frame.Visible
		if frame.Visible then
			scale.Scale = 0.85
			shadowScale.Scale = 0.85
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
			TweenService:Create(shadowScale, POP, { Scale = 1 }):Play()
		end
	end)
end
-- A little breathing room so card outlines are not cut off by the scroll edge.
local function listPadding()
	return make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3) })
end
local function button(props, onClick)
	props.Font = Enum.Font.FredokaOne
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	local b = make("TextButton", props, { corner(10) })
	styleButton(b)
	b.Activated:Connect(onClick)
	return b
end

local gui = make("ScreenGui", { Name = "PetsHud", ResetOnSpawn = false })

-- Pets button (left side, under My Garden) ----------------------------------
local petsWindow
local petsButton = button({
	Size = UDim2.fromOffset(140, 42), -- left menu column, slot 2
	Position = UDim2.new(0, 10, 0.5, -272),
	BackgroundColor3 = Color3.fromRGB(175, 95, 225),
	Text = "🐾 Pets",
	Parent = gui,
}, function()
	petsWindow.Visible = not petsWindow.Visible
end)
petsButton:SetAttribute("SideMenu", true)

-- Egg window ------------------------------------------------------------
local eggWindow = make("Frame", {
	Size = UDim2.fromOffset(380, 560),
	Position = UDim2.new(0.5, -190, 0.5, -280),
	BackgroundColor3 = Color3.fromRGB(45, 35, 60),
	Visible = false,
	Parent = gui,
}, { corner(16) })
window(eggWindow, Color3.fromRGB(145, 85, 210))
local eggTitle = text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = eggWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = eggWindow }, function()
	eggWindow.Visible = false
end)
text({ Size = UDim2.new(1, -32, 0, 20), Position = UDim2.fromOffset(16, 54), Text = "What's inside (chance per hatch):", TextColor3 = Color3.fromRGB(210, 200, 230), TextXAlignment = Enum.TextXAlignment.Left, Parent = eggWindow })
local oddsList = make("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -200), Position = UDim2.fromOffset(16, 76), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = eggWindow }, {
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	listPadding(),
})
local shinyNote = text({ Size = UDim2.new(1, -32, 0, 18), Position = UDim2.new(0, 16, 1, -112), Text = "", TextColor3 = Color3.fromRGB(255, 240, 150), TextXAlignment = Enum.TextXAlignment.Left, Parent = eggWindow })
local hatchButton
local robuxEggButton

-- Hatch reveal ----------------------------------------------------------
local reveal = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, Visible = false, ZIndex = 10, Parent = gui })
local revealEgg = make("Frame", { Size = UDim2.fromOffset(160, 200), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), ZIndex = 11, Parent = reveal }, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), gradient(0.75), outline(4, Color3.new(1, 1, 1)) })
local revealName = text({ Size = UDim2.fromOffset(500, 50), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.45, 120), ZIndex = 11, Text = "", Parent = reveal })
local revealSub = text({ Size = UDim2.fromOffset(500, 28), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.45, 172), ZIndex = 11, Text = "", Parent = reveal })

-- Sounds for the reveal. Every ID was checked against Roblox's audio library:
--   1842251033 Snare Drum Roll (APMOfficial)      9113966034 Crash Cymbal (ProSoundEffects)
--   9113959332 Crack Egg Crunchy 9 (ProSoundEffects)  1844584698 Winner fanfare (APMOfficial)
--   9116395089 Magic chimes (ProSoundEffects)      9117240797 Party Horn 6 (ProSoundEffects)
--   9112766176 Crowd Cheer And Applause 1 (ProSoundEffects)
local SoundService = game:GetService("SoundService")
local function revealSound(id, volume)
	local sound = Instance.new("Sound")
	pcall(function()
		sound.SoundId = "rbxassetid://" .. id
		sound.Volume = volume
		sound.Parent = SoundService
	end)
	return sound
end
local hatchSounds = {
	drumroll = revealSound(1842251033, 0.6),
	cymbal = revealSound(9113966034, 0.6),
	crack = revealSound(9113959332, 0.7),
	fanfare = revealSound(1844584698, 0.55),
	chimes = revealSound(9116395089, 0.6),
	horn = revealSound(9117240797, 0.6),
	cheer = revealSound(9112766176, 0.5),
}
local function playSound(name)
	pcall(function()
		hatchSounds[name].TimePosition = 0
		hatchSounds[name]:Play()
	end)
end
local function fadeOut(name, seconds)
	local sound = hatchSounds[name]
	local volume = sound.Volume
	local tween = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 })
	tween:Play()
	tween.Completed:Connect(function()
		sound:Stop()
		sound.Volume = volume
	end)
end

-- Extra layers for the big moments.
local revealRays = make("Frame", { Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), BackgroundTransparency = 1, Visible = false, ZIndex = 10, Parent = reveal })
for i = 1, 12 do
	make("Frame", {
		Size = UDim2.fromOffset(26, 900),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = i * 15,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = revealRays,
	})
end
local revealFlash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 14, Parent = reveal })
local revealBanner = text({ Size = UDim2.fromOffset(640, 76), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.45, -130), ZIndex = 13, Text = "", Visible = false, Parent = reveal })
local bannerScale = make("UIScale", { Scale = 1, Parent = revealBanner })
local cracks = {}
for i, spec in { { 0.5, 0.3, 70, 25 }, { 0.42, 0.45, 60, -35 }, { 0.6, 0.55, 64, 40 }, { 0.48, 0.68, 54, -20 } } do
	cracks[i] = make("Frame", {
		Size = UDim2.fromOffset(spec[3], 5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(spec[1], spec[2]),
		Rotation = spec[4],
		BackgroundColor3 = Color3.fromRGB(30, 20, 20),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 12,
		Parent = revealEgg,
	})
end
local skipReveal = false
reveal.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		skipReveal = true -- a tap closes the celebration early
	end
end)

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 220, 110),
	Color3.fromRGB(80, 160, 255), Color3.fromRGB(220, 110, 255), Color3.fromRGB(255, 255, 255),
}
local confettiRng = Random.new()
local function confetti(count, accent)
	for i = 1, count do
		local piece = Instance.new("Frame")
		piece.Size = UDim2.fromOffset(confettiRng:NextInteger(8, 16), confettiRng:NextInteger(10, 22))
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromScale(0.5, 0.45)
		piece.Rotation = confettiRng:NextInteger(0, 360)
		piece.BackgroundColor3 = (i % 4 == 0 and accent) or CONFETTI_COLORS[confettiRng:NextInteger(1, #CONFETTI_COLORS)]
		piece.BorderSizePixel = 0
		piece.ZIndex = 12
		piece.Parent = reveal
		-- Burst outward, then flutter down off the screen.
		local angle = confettiRng:NextNumber() * math.pi * 2
		local reach = confettiRng:NextNumber(0.12, 0.5)
		local burst = UDim2.fromScale(0.5 + math.cos(angle) * reach, 0.45 + math.sin(angle) * reach * 0.8 - 0.1)
		local out = TweenService:Create(piece, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = burst, Rotation = piece.Rotation + confettiRng:NextInteger(-200, 200) })
		out:Play()
		out.Completed:Connect(function()
			local fall = TweenService:Create(piece, TweenInfo.new(confettiRng:NextNumber(1.6, 3), Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
				Position = UDim2.fromScale(burst.X.Scale + confettiRng:NextNumber(-0.08, 0.08), 1.15),
				Rotation = piece.Rotation + confettiRng:NextInteger(-360, 360),
			})
			fall:Play()
			fall.Completed:Connect(function()
				piece:Destroy()
			end)
		end)
	end
end

local RARITY_RANK = {}
for i, rarity in Seeds.Rarities do
	RARITY_RANK[rarity] = i
end

-- The hatch moment scales with what came out:
--   Common / Uncommon: a quick wobble and pop.
--   Rare / Epic: drumroll, cracks, a flash, cymbal and confetti.
--   Legendary / Mythic / Shiny: longer drumroll, light rays, a huge double
--   burst of confetti, party horn and a cheering crowd.
local function playReveal(egg, result)
	local rank = RARITY_RANK[result.rarity] or 1
	if result.shiny then
		rank = math.max(rank, 5)
	end
	local tier = rank >= 5 and 3 or (rank >= 3 and 2 or 1)
	local info = result.kind == "power" and Powers.ByName[result.name] or Pets.ByName[result.name]
	local rarityColor = Seeds.RarityColors[result.rarity] or Color3.new(1, 1, 1)

	skipReveal = false
	reveal.Visible = true
	revealRays.Visible = false
	revealBanner.Visible = false
	revealFlash.BackgroundTransparency = 1
	revealEgg.BackgroundColor3 = egg.color
	revealEgg.Rotation = 0
	revealEgg.Size = UDim2.fromOffset(160, 200)
	revealName.Text = ""
	revealSub.Text = ""
	for _, crack in cracks do
		crack.Visible = false
	end

	-- Wobble faster and faster. Bigger moments wobble for longer and crack.
	local wobbles = ({ 4, 10, 16 })[tier]
	if tier >= 2 then
		playSound("drumroll")
	end
	for i = 1, wobbles do
		local progress = i / wobbles
		local angle = ((i % 2 == 0) and 1 or -1) * (10 + progress * 14)
		local tween = TweenService:Create(revealEgg, TweenInfo.new(0.3 - progress * 0.2), { Rotation = angle })
		tween:Play()
		tween.Completed:Wait()
		if tier >= 2 then
			local showing = math.floor(progress * #cracks + 0.001)
			for c = 1, showing do
				if not cracks[c].Visible then
					cracks[c].Visible = true
					playSound("crack")
				end
			end
		end
		if tier == 3 then -- the egg swells as it gets ready to burst
			revealEgg.Size = UDim2.fromOffset(160 + progress * 50, 200 + progress * 60)
		end
	end
	revealEgg.Rotation = 0
	for _, crack in cracks do
		crack.Visible = false
	end

	-- The reveal.
	if tier >= 2 then
		fadeOut("drumroll", 0.25)
		playSound("cymbal")
		revealFlash.BackgroundTransparency = 0
		TweenService:Create(revealFlash, TweenInfo.new(tier == 3 and 0.9 or 0.5), { BackgroundTransparency = 1 }):Play()
	else
		playSound("crack")
	end
	playSound("chimes")
	if tier >= 2 then
		playSound("fanfare")
	end
	revealEgg.BackgroundColor3 = info.color
	revealName.Text = (result.shiny and "SHINY " or "") .. result.name
	revealName.TextColor3 = result.shiny and Color3.fromRGB(255, 240, 120) or rarityColor
	revealSub.Text = ("%s%s  |  %s"):format(result.isNew and "NEW!  " or "", result.rarity, result.describe)
	revealSub.TextColor3 = rarityColor
	revealEgg.Size = UDim2.fromOffset(60, 60)
	local finalSize = ({ 170, 200, 240 })[tier]
	TweenService:Create(revealEgg, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(finalSize, finalSize) }):Play()

	local spin
	if tier >= 2 then
		revealBanner.Text = (result.shiny and "SHINY " or "") .. string.upper(result.rarity) .. "!"
		revealBanner.TextColor3 = rarityColor
		revealBanner.Visible = true
		bannerScale.Scale = 0.2
		TweenService:Create(bannerScale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = tier == 3 and 1.25 or 1 }):Play()
		confetti(tier == 3 and 90 or 50, rarityColor)
	end
	if tier == 3 then
		playSound("horn")
		playSound("cheer")
		revealRays.Visible = true
		revealRays.Rotation = 0
		for _, ray in revealRays:GetChildren() do
			ray.BackgroundColor3 = rarityColor
		end
		spin = TweenService:Create(revealRays, TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 })
		spin:Play()
		task.delay(0.7, function()
			if reveal.Visible then
				confetti(70, rarityColor)
				playSound("horn")
			end
		end)
	end

	-- Hold so the player can enjoy it; a tap skips ahead.
	local hold = ({ 1.6, 3, 4.5 })[tier]
	local waited = 0
	skipReveal = false
	while waited < hold and not skipReveal do
		waited += task.wait(0.05)
	end
	if spin then
		spin:Cancel()
	end
	if tier == 3 then
		fadeOut("cheer", 0.6)
	end
	revealRays.Visible = false
	revealBanner.Visible = false
	reveal.Visible = false
end

local function renderEgg()
	local egg = Pets.EggByName[currentEgg] or Powers.CapsuleByName[currentEgg]
	if not egg then
		return
	end
	local isCapsule = Powers.CapsuleByName[currentEgg] ~= nil
	eggTitle.Text = egg.name
	for _, child in oddsList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, entry in egg.odds do
		local entryName = isCapsule and entry.power or entry.pet
		local info = isCapsule and Powers.ByName[entryName] or Pets.ByName[entryName]
		local blurb = isCapsule and Powers.describe(entryName) or Pets.describe(entryName)
		make("Frame", { Size = UDim2.new(1, -12, 0, 38), LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(48, 36, 66), Parent = oddsList }, {
			corner(10),
			gradient(0.6),
			outline(2, Seeds.RarityColors[info.rarity]),
			make("Frame", { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(8, 7), BackgroundColor3 = info.color }, { corner(12), gradient(0.8), outline(1.5) }),
			text({ Size = UDim2.new(0.45, 0, 0, 20), Position = UDim2.fromOffset(40, 2), Text = entryName, TextXAlignment = Enum.TextXAlignment.Left }),
			text({ Size = UDim2.new(0.6, 0, 0, 13), Position = UDim2.fromOffset(40, 23), Text = blurb, TextColor3 = Color3.fromRGB(190, 190, 210), TextXAlignment = Enum.TextXAlignment.Left }),
			text({ Size = UDim2.new(0.3, -10, 0, 26), Position = UDim2.new(0.7, 0, 0, 6), Text = entry.chance .. "%", TextColor3 = Seeds.RarityColors[info.rarity], TextXAlignment = Enum.TextXAlignment.Right }),
		})
		-- Pick this exact pet with Robux (Coin eggs only). Nothing random: you
		-- get the pet on this row. The price is on the button.
		local pick = (not isCapsule) and egg.currency == "Coins" and not egg.weekendOnly and Products.Picks[info.rarity]
		if pick and pick.id ~= 0 then
			local row = oddsList:GetChildren()[#oddsList:GetChildren()]
			for _, child in row:GetChildren() do
				if child:IsA("TextLabel") and child.Text == entry.chance .. "%" then
					child.Position = UDim2.new(0.42, 0, 0, 6) -- make room for the button
					child.Size = UDim2.new(0.2, 0, 0, 26)
				end
			end
			local saved = state and state.store and state.store.pickTokens and (state.store.pickTokens[info.rarity] or 0) > 0
			button({
				Size = UDim2.fromOffset(104, 30),
				Position = UDim2.new(1, -110, 0, 4),
				BackgroundColor3 = Color3.fromRGB(40, 160, 90),
				Text = saved and "GET (paid)" or ("GET  R$ " .. pick.price),
				Parent = row,
			}, function()
				local answer = Remotes.PickPet:InvokeServer(entryName)
				if typeof(answer) == "number" then
					MarketplaceService:PromptProductPurchase(player, answer)
				end
			end)
		end
	end
	shinyNote.Text = isCapsule and "Give Powers to your pets in the Pets menu." or ("Any hatch has a 1 in %d chance to be Shiny (double power)."):format(math.floor(1 / Pets.ShinyChance + 0.5))
	local currency = egg.currency == "Coins" and "Coins" or "Bug Shells"
	hatchButton.Text = ("%s for %d %s"):format(isCapsule and "Open" or "Hatch", egg.cost, currency)
	-- Robux egg: same odds as listed above. Only offered where Roblox allows
	-- paid random items, and only while Rancher Roy has the egg in stock.
	local product = Products.Eggs[currentEgg]
	local inStock = false
	for _, item in (state and state.pets and state.pets.shop and state.pets.shop.items) or {} do
		if item.name == currentEgg and item.inStock and (item.left or 0) > 0 then
			inStock = true
		end
	end
	local allowed = product ~= nil and product.id ~= 0 and inStock and state ~= nil and state.store ~= nil and state.store.luckAllowed == true
	robuxEggButton.Visible = allowed
	hatchButton.Size = allowed and UDim2.new(0.5, -20, 0, 56) or UDim2.new(1, -32, 0, 56)
	if allowed then
		robuxEggButton.Text = ("Hatch for R$ %d"):format(product.price)
	end
end

robuxEggButton = button({
	Size = UDim2.new(0.5, -20, 0, 56),
	Position = UDim2.new(0.5, 4, 1, -76),
	BackgroundColor3 = Color3.fromRGB(40, 160, 90),
	Text = "Hatch for R$",
	Visible = false,
	Parent = eggWindow,
}, function()
	local product = Products.Eggs[currentEgg]
	if product and product.id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, product.id)
	end
end)

hatchButton = button({
	Size = UDim2.new(1, -32, 0, 56),
	Position = UDim2.new(0, 16, 1, -76),
	BackgroundColor3 = Color3.fromRGB(90, 180, 90),
	Text = "Hatch",
	Parent = eggWindow,
}, function()
	if hatching or not currentEgg then
		return
	end
	hatching = true
	-- Tells the sound script that this hatch has its own soundtrack.
	player:SetAttribute("HatchRevealBusy", true)
	local ok, result = Remotes.HatchEgg:InvokeServer(currentEgg)
	if ok then
		eggWindow.Visible = false
		local played, err = pcall(playReveal, Pets.EggByName[currentEgg] or Powers.CapsuleByName[currentEgg], result)
		if not played then
			warn("[Pets] Hatch reveal failed:", err)
			reveal.Visible = false
		end
		eggWindow.Visible = true
		player:SetAttribute("HatchRevealBusy", false)
	else
		player:SetAttribute("HatchRevealBusy", false)
		hatchButton.Text = tostring(result)
		task.delay(1.5, renderEgg)
	end
	hatching = false
end)

-- A picked pet arrived: celebrate it like a hatch.
Remotes:WaitForChild("PetPicked").OnClientEvent:Connect(function(petName, eggName)
	local wasOpen = eggWindow.Visible
	if typeof(petName) == "table" then
		-- A Robux egg hatched: `petName` is the hatch result.
		eggWindow.Visible = false
		pcall(playReveal, Pets.EggByName[eggName] or { color = Color3.new(1, 1, 1) }, petName)
		reveal.Visible = false
		eggWindow.Visible = wasOpen
		return
	end
	local info = Pets.ByName[petName]
	if not info then
		return
	end
	eggWindow.Visible = false
	pcall(playReveal, { color = info.color }, { kind = "pet", name = petName, rarity = info.rarity, shiny = false, isNew = false, describe = Pets.describe(petName) })
	reveal.Visible = false
	eggWindow.Visible = wasOpen
end)

Remotes.OpenEgg.OnClientEvent:Connect(function(eggName)
	currentEgg = eggName
	renderEgg()
	eggWindow.Visible = true
end)

-- Pet shop menu (Rancher Roy): every egg and capsule in one list ----------
local shopWindow = make("Frame", {
	Size = UDim2.fromOffset(420, 500),
	Position = UDim2.new(0.5, -210, 0.5, -250),
	BackgroundColor3 = Color3.fromRGB(60, 42, 28),
	Visible = false,
	Parent = gui,
}, { corner(16) })
window(shopWindow, Color3.fromRGB(205, 125, 50))
local shopTitle = text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Rancher Roy's Pets", TextXAlignment = Enum.TextXAlignment.Left, Parent = shopWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = shopWindow }, function()
	shopWindow.Visible = false
end)
local shopList = make("ScrollingFrame", {
	Size = UDim2.new(1, -24, 1, -64),
	Position = UDim2.fromOffset(12, 54),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = shopWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }), listPadding() })

local function shortCost(n)
	if n >= 1e6 then
		return ("%gM"):format(n / 1e6)
	elseif n >= 1e3 then
		return ("%gK"):format(n / 1e3)
	end
	return tostring(n)
end

local function shopRow(order, item, isCapsule, left)
	local soldOut = left ~= nil and left <= 0
	local row = make("TextButton", {
		Size = UDim2.new(1, -12, 0, 62),
		LayoutOrder = order,
		BackgroundColor3 = soldOut and Color3.fromRGB(70, 62, 56) or Color3.fromRGB(112, 80, 52),
		Text = "",
		AutoButtonColor = not soldOut,
		Parent = shopList,
	}, { corner(12), gradient(0.6) })
	if not soldOut then
		press(row, 0.97)
	end
	-- Egg-shaped (or pill-shaped for capsules) picture in the item's colour.
	make("Frame", {
		Size = isCapsule and UDim2.fromOffset(46, 30) or UDim2.fromOffset(38, 48),
		Position = isCapsule and UDim2.fromOffset(9, 16) or UDim2.fromOffset(13, 7),
		BackgroundColor3 = item.color,
		BackgroundTransparency = soldOut and 0.6 or 0,
		Parent = row,
	}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), gradient(0.75), make("UIStroke", { Thickness = 2, Color = OUTLINE, Transparency = soldOut and 0.6 or 0 }) })
	text({ Size = UDim2.new(1, -190, 0, 28), Position = UDim2.fromOffset(66, 6), Text = item.name, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
	-- Rarity tag in its colour, then stock.
	local tier = not isCapsule and Pets.EggTier[item.name] or nil
	local tierColor = tier and Seeds.RarityColors[tier] or Color3.fromRGB(230, 210, 180)
	if tier then
		make("UIStroke", { Thickness = 2.5, Color = tierColor, Transparency = soldOut and 0.5 or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = row })
		text({ Size = UDim2.fromOffset(92, 20), Position = UDim2.fromOffset(66, 36), Text = tier, TextColor3 = tierColor, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
	end
	if not tier then
		outline(2.5, item.color).Parent = row
	end
	local sub = isCapsule and "Gives your pet a Power" or (soldOut and "SOLD OUT" or ("%d left"):format(left or 0))
	if soldOut and item.weekendOnly and not (state and state.swarmWeekend) then
		sub = "WEEKENDS ONLY"
	end
	text({
		Size = tier and UDim2.new(1, -286, 0, 20) or UDim2.new(1, -190, 0, 20),
		Position = UDim2.fromOffset(tier and 162 or 66, 36),
		Text = sub,
		TextColor3 = soldOut and Color3.fromRGB(255, 120, 120) or Color3.fromRGB(230, 210, 180),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	local coins = item.currency == "Coins"
	local priceTag = text({
		Size = UDim2.fromOffset(112, 40),
		Position = UDim2.new(1, -120, 0, 11),
		BackgroundTransparency = 0,
		BackgroundColor3 = soldOut and Color3.fromRGB(105, 105, 110) or (coins and Color3.fromRGB(80, 185, 80) or Color3.fromRGB(175, 90, 215)),
		Text = shortCost(item.cost) .. (coins and " Coins" or " Shells"),
		Parent = row,
	})
	corner(10).Parent = priceTag
	gradient().Parent = priceTag
	outline(2).Parent = priceTag
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = priceTag })
	row.Activated:Connect(function()
		if soldOut then
			return
		end
		shopWindow.Visible = false
		currentEgg = item.name
		renderEgg()
		eggWindow.Visible = true
	end)
end

-- Eggs rotate: only the ones Rancher Roy has right now are listed.
local shopRestockAt = 0
local clockOffset = 0
local function renderShop()
	for _, child in shopList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local shop = state and state.pets and state.pets.shop
	for i, entry in (shop and shop.items) or {} do
		local egg = Pets.EggByName[entry.name]
		if egg then
			shopRow(i, egg, false, entry.left)
		end
	end
	for i, capsule in Powers.Capsules do
		shopRow(100 + i, capsule, true, nil)
	end
	shopRestockAt = shop and shop.restockAt or 0
end

task.spawn(function()
	while true do
		if shopWindow.Visible then
			local left = math.max(0, shopRestockAt - (os.time() + clockOffset))
			shopTitle.Text = ("Rancher Roy  |  new eggs in %d:%02d"):format(left // 60, left % 60)
		end
		task.wait(1)
	end
end)

Remotes:WaitForChild("OpenPetShop").OnClientEvent:Connect(function()
	eggWindow.Visible = false
	renderShop()
	shopWindow.Visible = true
end)

-- Pet Gym (Coach Flex): retrain a pet's Ability for Coins -------------------
local gymWindow = make("Frame", {
	Size = UDim2.fromOffset(460, 500),
	Position = UDim2.new(0.5, -230, 0.5, -250),
	BackgroundColor3 = Color3.fromRGB(28, 40, 70),
	Visible = false,
	Parent = gui,
}, { corner(16) })
window(gymWindow, Color3.fromRGB(60, 115, 215))
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "Coach Flex's Pet Gym", TextXAlignment = Enum.TextXAlignment.Left, Parent = gymWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = gymWindow }, function()
	gymWindow.Visible = false
end)
-- The chances are always shown, so players know what a training can give.
local chance = { 0, 0, 0 }
for _, a in Abilities.List do
	chance[a.tier] += a.chance
end
local gymInfo = text({
	Size = UDim2.new(1, -32, 0, 36),
	Position = UDim2.fromOffset(16, 54),
	Text = ("Training gives a new random Ability.\nChances: small %d%%  |  big %d%%  |  huge %d%%"):format(chance[1], chance[2], chance[3]),
	TextColor3 = Color3.fromRGB(200, 215, 245),
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = gymWindow,
})
local gymList = make("ScrollingFrame", {
	Size = UDim2.new(1, -24, 1, -104),
	Position = UDim2.fromOffset(12, 94),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = gymWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }), listPadding() })

local training = false
local function renderGym()
	for _, child in gymList:GetChildren() do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local list = (state and state.pets and state.pets.list) or {}
	if #list == 0 then
		text({ Size = UDim2.new(1, -8, 0, 60), Text = "You have no pets yet. Buy an egg from Rancher Roy first!", Parent = gymList })
		return
	end
	local sorted = table.clone(list)
	table.sort(sorted, function(a, b)
		if a.equipped ~= b.equipped then
			return a.equipped
		end
		return a.name < b.name
	end)
	for order, pet in sorted do
		local info = Pets.ByName[pet.name]
		local ability = Abilities.ByName[pet.ability]
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 62), LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(34, 48, 88), Parent = gymList }, {
			corner(12),
			gradient(0.6),
			outline(2.5, ability and Abilities.TierColors[ability.tier] or OUTLINE),
			make("Frame", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(10, 14), BackgroundColor3 = info and info.color or Color3.new(1, 1, 1) }, { corner(17), gradient(0.8), outline(2) }),
			text({ Size = UDim2.new(1, -200, 0, 24), Position = UDim2.fromOffset(52, 6), Text = (pet.shiny and "Shiny " or "") .. pet.name .. (pet.equipped and "  (equipped)" or ""), TextXAlignment = Enum.TextXAlignment.Left }),
			text({
				Size = UDim2.new(1, -200, 0, 20),
				Position = UDim2.fromOffset(52, 34),
				Text = ability and (ability.name .. ": " .. ability.text) or "No Ability",
				TextColor3 = ability and Abilities.TierColors[ability.tier] or Color3.fromRGB(150, 150, 160),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		})
		local trainButton
		trainButton = button({
			Size = UDim2.fromOffset(128, 42),
			Position = UDim2.new(1, -138, 0, 10),
			BackgroundColor3 = Color3.fromRGB(220, 60, 60),
			Text = ("Train  %s"):format(shortCost(pet.trainCost or 0)),
			Parent = row,
		}, function()
			if training then
				return
			end
			training = true
			trainButton.Text = "Training..."
			local ok, result = Remotes.TrainPet:InvokeServer(pet.id)
			training = false
			if ok then
				gymInfo.Text = ("%s learned %s!\n%s"):format(pet.name, result.name, result.text)
				gymInfo.TextColor3 = Abilities.TierColors[result.tier]
			else
				gymInfo.Text = tostring(result)
				gymInfo.TextColor3 = Color3.fromRGB(255, 130, 130)
				trainButton.Text = ("Train  %s"):format(shortCost(pet.trainCost or 0))
			end
		end)
	end
end

Remotes:WaitForChild("OpenGym").OnClientEvent:Connect(function()
	renderGym()
	gymWindow.Visible = true
end)

-- Pets window -----------------------------------------------------------
petsWindow = make("Frame", {
	Size = UDim2.fromOffset(500, 480),
	Position = UDim2.new(0.5, -250, 0.5, -240),
	BackgroundColor3 = Color3.fromRGB(40, 30, 55),
	Visible = false,
	Parent = gui,
}, { corner(16) })
window(petsWindow, Color3.fromRGB(150, 85, 215))
text({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.fromOffset(16, 8), Text = "My Pets", TextXAlignment = Enum.TextXAlignment.Left, Parent = petsWindow })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = petsWindow }, function()
	petsWindow.Visible = false
end)
local petsSummary = text({ Size = UDim2.new(1, -32, 0, 40), Position = UDim2.fromOffset(16, 54), Text = "", TextColor3 = Color3.fromRGB(220, 210, 240), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = petsWindow })
local petsList = make("ScrollingFrame", {
	Size = UDim2.new(1, -24, 1, -104),
	Position = UDim2.fromOffset(12, 96),
	BackgroundTransparency = 1,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = petsWindow,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }), listPadding() })

local rarityRank = {}
for i, r in Seeds.Rarities do
	rarityRank[r] = i
end

-- Power picker ----------------------------------------------------------
local picker = make("Frame", {
	Size = UDim2.fromOffset(340, 400),
	Position = UDim2.new(0.5, -170, 0.5, -200),
	BackgroundColor3 = Color3.fromRGB(30, 35, 60),
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, { corner(16) })
window(picker, Color3.fromRGB(80, 100, 200))
local pickerTitle = text({ Size = UDim2.new(1, -70, 0, 36), Position = UDim2.fromOffset(16, 8), Text = "", ZIndex = 5, TextXAlignment = Enum.TextXAlignment.Left, Parent = picker })
button({ Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", ZIndex = 5, Parent = picker }, function()
	picker.Visible = false
end)
local pickerList = make("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -60), Position = UDim2.fromOffset(12, 52), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 5, Parent = picker }, {
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	listPadding(),
})

function openPicker(pet)
	picker.Visible = true
	pickerTitle.Text = "Power for " .. pet.name
	for _, child in pickerList:GetChildren() do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local order = 0
	if pet.power then
		order += 1
		button({ Size = UDim2.new(1, -12, 0, 40), LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(170, 70, 70), Text = "Take off " .. pet.power, ZIndex = 5, Parent = pickerList }, function()
			Remotes.SetPower:FireServer(pet.id, nil)
			picker.Visible = false
		end)
	end
	local owned = (state and state.pets and state.pets.powers) or {}
	for _, power in Powers.List do
		local count = owned[power.name]
		if count and count > 0 then
			order += 1
			button({
				Size = UDim2.new(1, -12, 0, 52),
				LayoutOrder = order,
				BackgroundColor3 = Color3.fromRGB(58, 64, 104),
				TextColor3 = power.color,
				Text = ("%s x%d  (%s)\n%s"):format(power.name, count, power.rarity, power.effect),
				ZIndex = 5,
				Parent = pickerList,
			}, function()
				Remotes.SetPower:FireServer(pet.id, power.name)
				picker.Visible = false
			end)
		end
	end
	if order == 0 then
		text({ Size = UDim2.new(1, -8, 0, 60), Text = "No Powers yet. Buy a Power Capsule from Rancher Roy!", ZIndex = 5, Parent = pickerList })
	end
end

local function renderPets()
	local view = state and state.pets
	if not view then
		return
	end
	local equippedCount = 0
	for _, pet in view.list do
		if pet.equipped then
			equippedCount += 1
		end
	end
	petsSummary.Text = ("Equipped %d/%d  |  Pet Index %d/%d  |  Powers %d/%d\n+%d%% grow speed  |  Guard %d  |  %d Bug Shells"):format(
		equippedCount, view.slots, view.indexCount, view.indexTotal, view.powerIndexCount, view.powerIndexTotal,
		math.floor(view.growSpeed * 100 + 0.5), view.guard, view.bugShells)

	for _, child in petsList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local sorted = table.clone(view.list)
	table.sort(sorted, function(a, b)
		if a.equipped ~= b.equipped then
			return a.equipped
		end
		if a.shiny ~= b.shiny then
			return a.shiny
		end
		return (rarityRank[a.rarity] or 0) > (rarityRank[b.rarity] or 0)
	end)
	for order, pet in sorted do
		local info = Pets.ByName[pet.name]
		local rarityColor = Seeds.RarityColors[pet.rarity] or Color3.new(1, 1, 1)
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 64), LayoutOrder = order, BackgroundColor3 = Color3.fromRGB(50, 38, 70), Parent = petsList }, {
			corner(12),
			gradient(0.6),
			make("UIStroke", { Thickness = pet.equipped and 3.5 or 2, Color = pet.equipped and Color3.fromRGB(255, 215, 0) or rarityColor }),
			make("Frame", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(10, 11), BackgroundColor3 = info and info.color or Color3.new(1, 1, 1) }, { corner(17), gradient(0.8), outline(2) }),
			text({ Size = UDim2.new(0, 190, 0, 24), Position = UDim2.fromOffset(52, 3), Text = (pet.shiny and "Shiny " or "") .. pet.name, TextColor3 = pet.shiny and Color3.fromRGB(255, 240, 120) or Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left }),
			text({ Size = UDim2.new(0, 190, 0, 14), Position = UDim2.fromOffset(52, 28), Text = pet.rarity .. "  |  " .. pet.describe, TextColor3 = rarityColor, TextXAlignment = Enum.TextXAlignment.Left }),
			text({ Size = UDim2.new(0, 190, 0, 14), Position = UDim2.fromOffset(52, 44), Text = (Abilities.ByName[pet.ability] and Abilities.ByName[pet.ability].text or "No Ability") .. (pet.power and ("  |  " .. pet.power) or ""), TextColor3 = pet.power and Powers.ByName[pet.power].color or Color3.fromRGB(190, 230, 190), TextXAlignment = Enum.TextXAlignment.Left }),
		})
		button({ Size = UDim2.fromOffset(64, 36), Position = UDim2.new(1, -220, 0, 14), BackgroundColor3 = Color3.fromRGB(90, 120, 225), Text = "Power", Parent = row }, function()
			openPicker(pet)
		end)
		button({ Size = UDim2.fromOffset(84, 36), Position = UDim2.new(1, -150, 0, 14), BackgroundColor3 = pet.equipped and Color3.fromRGB(130, 130, 140) or Color3.fromRGB(80, 185, 80), Text = pet.equipped and "Unequip" or "Equip", Parent = row }, function()
			Remotes.EquipPet:FireServer(pet.id)
		end)
		local confirmRelease = false
		local releaseButton
		releaseButton = button({ Size = UDim2.fromOffset(54, 36), Position = UDim2.new(1, -60, 0, 14), BackgroundColor3 = Color3.fromRGB(190, 70, 70), Text = "Free", Parent = row }, function()
			if not confirmRelease then
				confirmRelease = true
				releaseButton.Text = "Sure?"
				return
			end
			Remotes.ReleasePet:FireServer(pet.id)
		end)
	end
end

Remotes.StateChanged.OnClientEvent:Connect(function(newState)
	state = newState
	clockOffset = (state.now or os.time()) - os.time()
	renderPets()
	if shopWindow.Visible then
		renderShop()
	end
	if gymWindow.Visible then
		renderGym()
	end
end)

-- Shrink the whole HUD on small screens (phones).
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
