-- Music, ambience and sound effects. Everything here is driven by signals a
-- client can already see: the StateChanged snapshot, Notify toasts, the
-- "open window" remotes, proximity prompts and button presses.
--
-- ASSET TABLE. Every id below was looked up on Roblox's public toolbox API
-- (apis.roblox.com/toolbox-service/v1/items/details) and came back as
-- typeId 3 (Audio), free, from an official / licensed-library uploader:
--   "Roblox" (creator id 1), "APMOfficial" (7462718749, licensed APM music),
--   "ProSoundEffects" (7462895450, licensed Pro Sound Effects library).
-- Nobody has listened to them here: they were picked by name, length and tags.
--
-- MUSIC
--   1837879082       Paradise Falls                                  APMOfficial  162 s  calm (normal months)
--   1838667168       We Wish You A Merry Christmas (Instrumental)    APMOfficial  133 s  calm (December)
--   1839465913       Battle Action                                   APMOfficial  105 s  attack
--   1837301451       Epic Battle Simulator                           APMOfficial  232 s  MEGA attack  (not used: too intense for an all-ages game; MEGA uses Battle Action)
-- AMBIENCE
--   9112748214       Birds Exterior Ambience 1 (SFX)                 ProSoundEffects  36 s  normal months
--   9114057104       Desert Wind Whistley Light Gusts 1 (SFX)        ProSoundEffects  37 s  December
-- SOUND EFFECTS
--   127645268874265  CoinTransfer_01                                 Roblox           coins went up
--   9113728625       Cash Register 1 (SFX)                           ProSoundEffects  "Sold for ..." toast
--   17208380755      Roblox GUI - Purchase                           Roblox           coins went down (bought something)
--   15675055424      Roblox_UI_Cute_Pop                              Roblox           harvest (backpack grew)
--   9114083260       Dirt Dig Dirt Throws From Shovel 1 (SFX)        ProSoundEffects  planting (seeds went down)
--   9113959332       Crack Egg Crunchy 9 (SFX)                       ProSoundEffects  new pet: egg cracks
--   9116395089       Magic Glows Soft Clusters Of Chiming Hits 4     ProSoundEffects  new pet: sparkle
--   1844584698       Winner                                          APMOfficial      new pet: short fanfare (5 s)
--   9113085764       Alarm Buzzer 5 (SFX)                            ProSoundEffects  attack starts
--   162670113        UFO Flying                                      Roblox           UFO attack starts
--   12222152         splat.wav                                       Roblox           attacker squashed
--   9113663566       Cake Wet Splats 4 (SFX)                         ProSoundEffects  attacker squashed (second voice)
--   9114277757       Electric Zaps 12 (SFX)                          ProSoundEffects  attacker zapped while a robot is on duty
--   9116236630       Laser Cannon 1702 (SFX)                         ProSoundEffects  robot laser (second voice)
--   9118329245       Robot Servo 6 (SFX)                             ProSoundEffects  a robot comes on duty
--   12222253         victory.wav                                     Roblox           attack beaten
--   17208361335      Roblox GUI - Notification High                  Roblox           big toast
--   17208372272      Roblox GUI - Notification Low                   Roblox           red warning toast
--   9116394545       Magic Glows Soft Clusters Of Chiming Hits 1     ProSoundEffects  quest / reward / collection toast
--   9119447936       Sparkle Bell Tree Wind Chimes 1 (SFX)           ProSoundEffects  weather changed
--   15675024286      Roblox_UI_Whoosh_01                             Roblox           a window opened
--   15675032796      Roblox_UI_Small_Click                           Roblox           prompt used / button pressed
-- BUILT-IN rbxasset:// FILES: none used.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local IS_DECEMBER = os.date("!%m") == "12"

local MUSIC_VOLUME = 0.3
local BATTLE_VOLUME = 0.35
local AMBIENCE_VOLUME = IS_DECEMBER and 0.16 or 0.14
local AMBIENCE_BATTLE_VOLUME = 0.05
local FADE_TIME = 1.5

local folder = Instance.new("Folder")
folder.Name = "SwarmAudio"
folder.Parent = SoundService

local assetIds = {} -- [Sound] = its asset, until it is needed (see load)

-- Never errors: a bad or blocked id just gives a silent Sound.
local function sound(name, id, volume, looped)
	local s = Instance.new("Sound")
	pcall(function()
		s.Name = name
		s.Volume = volume
		s.Looped = looped or false
		s.Parent = folder
	end)
	assetIds[s] = "rbxassetid://" .. tostring(id)
	return s
end

-- A sound's file is only downloaded and kept in memory from its first use.
local function load(s)
	if s.SoundId == "" then
		pcall(function()
			s.SoundId = assetIds[s]
		end)
	end
end

---------------------------------------------------------------------------
-- Music and ambience
---------------------------------------------------------------------------

local tracks = {
	calm = sound("CalmMusic", IS_DECEMBER and 1838667168 or 1837879082, 0, true),
	battle = sound("BattleMusic", 1839465913, 0, true),
	mega = sound("MegaBattleMusic", 1839465913, 0, true),
	ambience = sound("Ambience", IS_DECEMBER and 9114057104 or 9112748214, 0, true),
}

local muted = false
local inBattle = false
local megaBattle = false
local battleStartedAt = 0
local megaHintAt = -100 -- os.clock() of the last "MEGA ..." toast

local tweens = {}
local targets = {}

-- Cross-fade helper. A track that has faded to silence is paused so only
-- the tracks you can hear are streaming.
local function fade(key, volume)
	local s = tracks[key]
	if targets[key] == volume then
		return
	end
	targets[key] = volume
	pcall(function()
		if tweens[key] then
			tweens[key]:Cancel()
		end
		if volume > 0 and not s.Playing then
			load(s)
			s.Playing = true
		end
		local tween = TweenService:Create(s, TweenInfo.new(FADE_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Volume = volume })
		tweens[key] = tween
		tween:Play()
	end)
	if volume <= 0 then
		task.delay(FADE_TIME + 0.2, function()
			if targets[key] == 0 then
				pcall(function()
					s.Playing = false
				end)
			end
		end)
	end
end

local function applyMusic()
	if muted then
		fade("calm", 0)
		fade("battle", 0)
		fade("mega", 0)
		fade("ambience", 0)
		return
	end
	fade("calm", inBattle and 0 or MUSIC_VOLUME)
	fade("battle", (inBattle and not megaBattle) and BATTLE_VOLUME or 0)
	fade("mega", (inBattle and megaBattle) and BATTLE_VOLUME or 0)
	fade("ambience", inBattle and AMBIENCE_BATTLE_VOLUME or AMBIENCE_VOLUME)
end

applyMusic()

---------------------------------------------------------------------------
-- Sound effects
---------------------------------------------------------------------------

-- name = { sound, minimum seconds between plays }
local sfx = {
	coin = { sound("Coin", "127645268874265", 0.45), 0.15 },
	register = { sound("Register", 9113728625, 0.5), 0.4 },
	purchase = { sound("Purchase", 17208380755, 0.5), 0.2 },
	pop = { sound("HarvestPop", 15675055424, 0.55), 0.08 },
	plant = { sound("Plant", 9114083260, 0.45), 0.12 },
	eggCrack = { sound("EggCrack", 9113959332, 0.6), 0.5 },
	sparkle = { sound("Sparkle", 9116395089, 0.55), 0.5 },
	fanfare = { sound("Fanfare", 1844584698, 0.5), 3 },
	alarm = { sound("Alarm", 9113085764, 0.5), 2 },
	ufo = { sound("Ufo", 162670113, 0.45), 5 },
	splat = { sound("Splat", 12222152, 0.5), 0.12 },
	splat2 = { sound("Splat2", 9113663566, 0.45), 0.12 },
	zap = { sound("Zap", 9114277757, 0.4), 0.12 },
	laser = { sound("Laser", 9116236630, 0.4), 0.12 },
	servo = { sound("RobotServo", 9118329245, 0.5), 2 },
	win = { sound("Win", 12222253, 0.6), 2 },
	big = { sound("BigToast", 17208361335, 0.5), 0.8 },
	warn = { sound("WarnToast", 17208372272, 0.45), 1 },
	chime = { sound("Chime", 9116394545, 0.5), 0.5 },
	weather = { sound("Weather", 9119447936, 0.4), 5 },
	whoosh = { sound("Whoosh", 15675024286, 0.45), 0.25 },
	click = { sound("Click", 15675032796, 0.4), 0.07 },
}

local lastPlayed = {}
local rng = Random.new()

-- Plays an effect unless it played too recently. `pitch` is the playback
-- speed; `wobble` adds a little random variation so repeats don't sound
-- identical.
local function play(name, pitch, wobble)
	local entry = sfx[name]
	if not entry then
		return false
	end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < entry[2] then
		return false
	end
	lastPlayed[name] = now
	pcall(function()
		local s = entry[1]
		load(s)
		local speed = pitch or 1
		if wobble then
			speed += rng:NextNumber(-wobble, wobble)
		end
		s.PlaybackSpeed = math.clamp(speed, 0.5, 2)
		s.TimePosition = 0
		s:Play()
	end)
	return true
end

task.spawn(function()
	pcall(function()
		-- Only what the first minute needs; the rest loads when first played.
		local first = {}
		for _, name in { "plant", "pop", "coin", "click", "alarm", "win" } do
			load(sfx[name][1])
			table.insert(first, sfx[name][1])
		end
		ContentProvider:PreloadAsync(first)
	end)
end)

---------------------------------------------------------------------------
-- Music on/off button, top left under the Roblox menu.
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "AudioHud"
gui.ResetOnSpawn = false
local toggle = Instance.new("TextButton")
toggle.Size = UDim2.fromOffset(140, 34) -- left menu column, slot 6 (last)
toggle.Position = UDim2.new(0, 10, 0.5, -80)
toggle.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
toggle.Font = Enum.Font.FredokaOne
toggle.TextScaled = true
toggle.TextColor3 = Color3.new(1, 1, 1)
toggle.Text = "🎵 Music On"
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = toggle
toggle:SetAttribute("SideMenu", true)
toggle.Parent = gui
toggle.Activated:Connect(function()
	muted = not muted
	toggle.Text = muted and "🔇 Music Off" or "🎵 Music On"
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
local playerGui = player:WaitForChild("PlayerGui")
gui.Parent = playerGui

---------------------------------------------------------------------------
-- State snapshot: compare with the previous one and play what changed.
---------------------------------------------------------------------------

local function count(t)
	local n = 0
	if type(t) == "table" then
		for _ in t do
			n += 1
		end
	end
	return n
end

local function seedTotal(seeds)
	local n = 0
	if type(seeds) == "table" then
		for _, amount in seeds do
			if type(amount) == "number" then
				n += amount
			end
		end
	end
	return n
end

local function num(v)
	return type(v) == "number" and v or 0
end

local last = nil

local function onState(state)
	if type(state) ~= "table" then
		return
	end
	local swarm = type(state.swarm) == "table" and state.swarm or {}
	local weather = type(state.weather) == "table" and state.weather or {}
	local now = num(state.now) > 0 and state.now or os.time()
	local cur = {
		coins = num(state.coins),
		seeds = seedTotal(state.seeds),
		backpack = num(state.backpackCount),
		pets = count(type(state.pets) == "table" and state.pets.list or nil),
		active = swarm.active == true,
		tutorial = swarm.tutorial == true,
		bugs = num(swarm.bugs),
		nextIsMega = swarm.nextIsMega == true,
		robotOn = num(swarm.robotUntil) > now,
		guardianOn = num(swarm.guardianUntil) > now,
		weather = weather.name,
	}

	if last then
		if cur.coins > last.coins then
			play("coin", 1, 0.06)
		elseif cur.coins < last.coins then
			play("purchase")
		end
		if cur.seeds < last.seeds then
			play("plant", 1.1, 0.12)
		end
		if cur.backpack > last.backpack then
			-- The pop climbs in pitch as the backpack fills up.
			local full = math.clamp(cur.backpack / math.max(num(state.backpackMax), 1), 0, 1)
			play("pop", 0.9 + full * 0.4, 0.04)
		end
		-- The egg window plays its own drumroll and fanfare for hatches made there.
		if cur.pets > last.pets and not player:GetAttribute("HatchRevealBusy") then
			play("eggCrack")
			task.delay(0.3, play, "sparkle")
			task.delay(0.5, play, "fanfare")
		end
		if cur.active and last.active and cur.bugs < last.bugs then
			if cur.robotOn or cur.guardianOn then
				play(rng:NextInteger(1, 3) == 1 and "laser" or "zap", 1.1, 0.2)
			else
				play(rng:NextInteger(1, 3) == 1 and "splat2" or "splat", 1, 0.2)
			end
		end
		if (cur.robotOn and not last.robotOn) or (cur.guardianOn and not last.guardianOn) then
			play("servo")
		end
		if cur.weather ~= nil and cur.weather ~= last.weather then
			play("weather")
		end
		if cur.active and not last.active then
			play("alarm")
			task.delay(0.45, function()
				lastPlayed.alarm = nil
				play("alarm", 1.12)
			end)
			if swarm.label == "UFOs" then
				task.delay(0.9, play, "ufo")
			end
		elseif last.active and not cur.active then
			play("win")
		end
	end

	if cur.active ~= inBattle then
		inBattle = cur.active
		if inBattle then
			battleStartedAt = os.clock()
			-- A MEGA attack is announced by its toast; the snapshot before the
			-- attack also says whether the next one is MEGA.
			megaBattle = not cur.tutorial
				and ((last ~= nil and last.nextIsMega) or os.clock() - megaHintAt < 5)
			pcall(function()
				tracks[megaBattle and "mega" or "battle"].TimePosition = 0
			end)
		else
			megaBattle = false
		end
		applyMusic()
	end
	last = cur
end

Remotes:WaitForChild("StateChanged").OnClientEvent:Connect(function(state)
	local ok, err = pcall(onState, state)
	if not ok then
		warn("Audio: " .. tostring(err))
	end
end)

---------------------------------------------------------------------------
-- Toasts, windows, prompts and buttons.
---------------------------------------------------------------------------

-- Waits for a remote without ever blocking the rest of this script.
local function onRemote(name, callback)
	task.spawn(function()
		local remote = Remotes:WaitForChild(name, 30)
		if remote and remote:IsA("RemoteEvent") then
			remote.OnClientEvent:Connect(function(...)
				pcall(callback, ...)
			end)
		end
	end)
end

onRemote("Notify", function(text, color, big)
	text = type(text) == "string" and text or ""
	if text:sub(1, 5) == "MEGA " then
		megaHintAt = os.clock()
		if inBattle and not megaBattle and os.clock() - battleStartedAt < 5 then
			megaBattle = true
			applyMusic()
		end
	end
	if text:find("Sold for", 1, true) then
		play("register", 1, 0.05)
	elseif text:find("attack", 1, true) or text:find("invad", 1, true) or text:find("overrun", 1, true) then
		return -- the alarm already covers these
	elseif text:find("Quest", 1, true) or text:find("reward", 1, true) or text:find("Collection", 1, true) or text:find("You got", 1, true) then
		play("chime")
	elseif big then
		play("big")
	elseif typeof(color) == "Color3" and color.R > 0.9 and color.G < 0.55 and color.B < 0.55 then
		play("warn")
	end
end)

for _, name in { "OpenShop", "OpenEgg", "OpenPetShop", "OpenGym", "OfferStarter" } do
	onRemote(name, function()
		play("whoosh", 1, 0.08)
	end)
end

ProximityPromptService.PromptTriggered:Connect(function()
	play("click", 1, 0.05)
end)

-- Every button in the player's menus gets a soft click.
local function hook(instance)
	if instance:IsA("GuiButton") then
		instance.Activated:Connect(function()
			play("click", 1.15, 0.05)
		end)
	end
end
for _, descendant in playerGui:GetDescendants() do
	hook(descendant)
end
playerGui.DescendantAdded:Connect(hook)
