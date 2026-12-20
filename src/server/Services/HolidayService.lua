-- Runs whichever holiday event is on today (see shared/Holidays.lua):
-- tells players about it, and during the Egg Hunt scatters glowing eggs
-- around the gardens to collect for Coins and free pet eggs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Holidays = require(ReplicatedStorage.Shared.Holidays)

local HolidayService = {}

local DataService, onChanged, notify, PetService
local folder
local eggs = {} -- { part, position }
local rng = Random.new()
local H = Holidays.Hunt

local PASTEL = { Color3.fromRGB(255, 170, 200), Color3.fromRGB(170, 220, 255), Color3.fromRGB(190, 255, 190), Color3.fromRGB(255, 240, 160), Color3.fromRGB(215, 180, 255) }

function HolidayService.current()
	return Holidays.current(os.time())
end

function HolidayService.view()
	local holiday = HolidayService.current()
	if not holiday then
		return nil
	end
	return { key = holiday.key, name = holiday.name, ends = holiday.ends, skin = holiday.skin }
end

local function spawnEgg()
	-- Somewhere on the grass between the plaza and the Wilds.
	local angle = rng:NextNumber() * math.pi * 2
	local distance = rng:NextNumber(45, GameConfig.Wilds.Inner - 6)
	local position = Vector3.new(math.cos(angle) * distance, 1.6, math.sin(angle) * distance)
	local part = Instance.new("Part")
	part.Name = "HuntEgg"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1.6, 2.1, 1.6)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Material = Enum.Material.Neon
	part.Color = PASTEL[rng:NextInteger(1, #PASTEL)]
	part.Position = position
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = part.Color
	sparkles.Parent = part
	part.Parent = folder
	table.insert(eggs, { part = part, position = position })
end

local function collect(player, data)
	local holiday = HolidayService.current()
	if not holiday then
		return
	end
	local year = os.date("!*t").year
	local id = holiday.key .. year
	if not data.hunt or data.hunt.id ~= id then
		data.hunt = { id = id, eggs = 0 }
	end
	data.hunt.eggs += 1
	data.coins += H.Coins
	local text = ("Egg found! +%d Coins (%d eggs so far)"):format(H.Coins, data.hunt.eggs)
	if data.hunt.eggs % H.FreeEggEvery == 0 then
		local ok = PetService.hatch(player, H.FreeEgg, true, true)
		if ok then
			text = ("%d eggs found! You win a free %s!"):format(data.hunt.eggs, H.FreeEgg)
		end
	end
	notify(player, text, Color3.fromRGB(255, 200, 230), true)
	onChanged(player)
end

local function huntTick()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local data = DataService.get(player)
		if root and data then
			for i = #eggs, 1, -1 do
				local egg = eggs[i]
				if (egg.position - root.Position).Magnitude < 5 then
					table.remove(eggs, i)
					egg.part:Destroy()
					task.delay(H.Respawn, spawnEgg)
					collect(player, data)
				end
			end
		end
	end
end

function HolidayService.addPlayer(player)
	local holiday = HolidayService.current()
	if holiday then
		task.delay(8, function()
			if player.Parent then
				local what = holiday.hunt and "Find the glowing eggs around the gardens!" or "Special attackers are on the way!"
				notify(player, ("%s is on until %s. %s"):format(holiday.name, holiday.ends, what), Color3.fromRGB(255, 200, 230), true)
			end
		end)
	end
end

function HolidayService.start(deps, petService)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	PetService = petService
	local holiday = HolidayService.current()
	if holiday and holiday.hunt then
		folder = Instance.new("Folder")
		folder.Name = "EggHunt"
		folder.Parent = workspace
		for _ = 1, H.Eggs do
			spawnEgg()
		end
		task.spawn(function()
			while true do
				task.wait(0.3)
				local ok, err = pcall(huntTick)
				if not ok then
					warn("[HolidayService]", err)
				end
			end
		end)
	end
end

return HolidayService
