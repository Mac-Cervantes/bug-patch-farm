-- Pets: hatching eggs, the pet inventory, equipping, the Pet Index, and the
-- floating pets that follow each player around.
-- Eggs here cost Coins or Bug Shells, which are earned by playing. A Robux egg
-- (milestone 4) must show these same odds before purchase and respect
-- PolicyService's ArePaidRandomItemsRestricted.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Pets = require(ReplicatedStorage.Shared.Pets)
local Powers = require(ReplicatedStorage.Shared.Powers)
local Seeds = require(ReplicatedStorage.Shared.Seeds)

local PetService = {}

local rng = Random.new()
local DataService, onChanged, notify, announce, track
local followers = {} -- [Player] = { {part, offsetAngle} }
local folder

local BIG_RARITIES = { Legendary = true, Mythic = true }

local function ensureData(data)
	data.pets = data.pets or {} -- list of { id, name, shiny, equipped }
	data.petIndex = data.petIndex or {} -- ["Bunny"] = true, ["Bunny:Shiny"] = true
	data.bugShells = data.bugShells or 0
	data.powers = data.powers or {} -- [powerName] = count not on a pet
	data.powerIndex = data.powerIndex or {} -- [powerName] = true
	return data
end

function PetService.slots(_player)
	return Pets.BaseSlots -- +2 Pet Slots gamepass hooks in here later
end

function PetService.equipped(player)
	local data = DataService.get(player)
	local list = {}
	if data then
		for _, pet in ensureData(data).pets do
			if pet.equipped then
				table.insert(list, pet)
			end
		end
	end
	return list
end

function PetService.getBoosts(player)
	return Powers.totalBoosts(PetService.equipped(player))
end

-- Followers ------------------------------------------------------------
local function clearFollowers(player)
	for _, f in followers[player] or {} do
		f.part:Destroy()
	end
	followers[player] = nil
end

local function buildFollowers(player)
	clearFollowers(player)
	local list = {}
	local equipped = PetService.equipped(player)
	for i, pet in equipped do
		local info = Pets.ByName[pet.name]
		local part = Instance.new("Part")
		part.Name = player.Name .. "_" .. pet.name
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(2, 2, 2)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Color = info.color
		part.Material = pet.shiny and Enum.Material.Neon or Enum.Material.SmoothPlastic
		if pet.shiny then
			local sparkles = Instance.new("Sparkles")
			sparkles.SparkleColor = Color3.fromRGB(255, 255, 180)
			sparkles.Parent = part
		end
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(120, 24)
		gui.StudsOffset = Vector3.new(0, 1.8, 0)
		gui.MaxDistance = 50
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0.3
		label.TextColor3 = Seeds.RarityColors[info.rarity] or Color3.new(1, 1, 1)
		label.Text = (pet.shiny and "Shiny " or "") .. pet.name .. (pet.power and ("\n" .. pet.power) or "")
		label.Parent = gui
		gui.Parent = part
		local power = pet.power and Powers.ByName[pet.power]
		if power then
			gui.Size = UDim2.fromOffset(120, 40)
			gui.StudsOffset = Vector3.new(0, 2.2, 0)
			local light = Instance.new("PointLight")
			light.Color = power.color
			light.Brightness = 2
			light.Range = 8
			light.Parent = part
			local aura = Instance.new("ParticleEmitter")
			aura.Color = ColorSequence.new(power.color)
			aura.LightEmission = 1
			aura.Rate = 12
			aura.Lifetime = NumberRange.new(0.4, 0.8)
			aura.Speed = NumberRange.new(1, 2)
			aura.Size = NumberSequence.new(0.4, 0)
			aura.Parent = part
		end
		part.Parent = folder
		table.insert(list, { part = part, angle = (i - 1) / math.max(1, #equipped) * math.pi * 2 })
	end
	followers[player] = list
end

-- Hatching ---------------------------------------------------------------
local function pay(data, item)
	if item.currency == "Coins" then
		if data.coins < item.cost then
			return false, "Not enough Coins."
		end
		data.coins -= item.cost
	else
		if data.bugShells < item.cost then
			return false, "Not enough Bug Shells."
		end
		data.bugShells -= item.cost
	end
	return true
end

local function openCapsule(player, data, capsule, free)
	if not free then
		local ok, err = pay(data, capsule)
		if not ok then
			return false, err
		end
		track(player, "capsule", 1)
	end
	local name = Powers.rollCapsule(capsule, rng)
	data.powers[name] = (data.powers[name] or 0) + 1
	local isNew = not data.powerIndex[name]
	data.powerIndex[name] = true
	local info = Powers.ByName[name]
	if BIG_RARITIES[info.rarity] then
		announce(("%s got the %s power %s!"):format(player.DisplayName, info.rarity, name), Seeds.RarityColors[info.rarity])
	end
	onChanged(player)
	return true, { kind = "power", name = name, rarity = info.rarity, isNew = isNew, describe = info.effect }
end

-- free = true for rewards (daily login, quests): no cost, no weekend check.
function PetService.hatch(player, eggName, free)
	if typeof(eggName) ~= "string" then
		return false, "Invalid egg."
	end
	local egg = Pets.EggByName[eggName]
	local capsule = Powers.CapsuleByName[eggName]
	local data = DataService.get(player)
	if not (egg or capsule) or not data then
		return false, "Invalid egg."
	end
	ensureData(data)
	local item = egg or capsule
	if item.weekendOnly and not free and not GameConfig.isSwarmWeekend(os.time()) then
		return false, "This only appears during Swarm Weekends."
	end
	if capsule then
		return openCapsule(player, data, capsule, free)
	end
	if #data.pets >= Pets.MaxInventory then
		return false, "Your pet inventory is full. Release some pets first."
	end
	if not free then
		local paid, err = pay(data, egg)
		if not paid then
			return false, err
		end
		track(player, "hatch", 1)
	end

	local petName = Pets.rollEgg(egg, rng)
	local shiny = rng:NextNumber() < Pets.ShinyChance
	local pet = { id = HttpService:GenerateGUID(false), name = petName, shiny = shiny, equipped = false }
	table.insert(data.pets, pet)

	-- Auto-equip into a free slot so new players feel the boost right away.
	if #PetService.equipped(player) < PetService.slots(player) then
		pet.equipped = true
		buildFollowers(player)
	end

	local isNew = not data.petIndex[petName]
	data.petIndex[petName] = true
	if shiny then
		isNew = isNew or not data.petIndex[petName .. ":Shiny"]
		data.petIndex[petName .. ":Shiny"] = true
	end

	local info = Pets.ByName[petName]
	if shiny or BIG_RARITIES[info.rarity] then
		announce(("%s hatched a %s%s %s!"):format(player.DisplayName, shiny and "SHINY " or "", info.rarity, petName), Seeds.RarityColors[info.rarity])
	end
	onChanged(player)
	return true, { kind = "pet", name = petName, shiny = shiny, rarity = info.rarity, isNew = isNew, describe = Pets.describe(petName, shiny) }
end

function PetService.toggleEquip(player, petId)
	local data = DataService.get(player)
	if not data or typeof(petId) ~= "string" then
		return
	end
	for _, pet in ensureData(data).pets do
		if pet.id == petId then
			if pet.equipped then
				pet.equipped = false
			elseif #PetService.equipped(player) < PetService.slots(player) then
				pet.equipped = true
			else
				notify(player, ("You can equip %d pets. Unequip one first."):format(PetService.slots(player)))
				return
			end
			buildFollowers(player)
			onChanged(player)
			return
		end
	end
end

function PetService.release(player, petId)
	local data = DataService.get(player)
	if not data or typeof(petId) ~= "string" then
		return
	end
	for i, pet in ensureData(data).pets do
		if pet.id == petId then
			if pet.power then
				data.powers[pet.power] = (data.powers[pet.power] or 0) + 1
			end
			table.remove(data.pets, i)
			if pet.equipped then
				buildFollowers(player)
			end
			onChanged(player)
			return
		end
	end
end

-- Gives a Power to a pet (powerName = nil takes it off). A Power already on
-- the pet goes back to the player's Power bag.
function PetService.setPower(player, petId, powerName)
	local data = DataService.get(player)
	if not data or typeof(petId) ~= "string" then
		return
	end
	if powerName ~= nil and (typeof(powerName) ~= "string" or not Powers.ByName[powerName]) then
		return
	end
	ensureData(data)
	if powerName and (data.powers[powerName] or 0) <= 0 then
		return
	end
	for _, pet in data.pets do
		if pet.id == petId then
			if pet.power then
				data.powers[pet.power] = (data.powers[pet.power] or 0) + 1
			end
			pet.power = powerName
			if powerName then
				data.powers[powerName] -= 1
				if data.powers[powerName] <= 0 then
					data.powers[powerName] = nil
				end
			end
			if pet.equipped then
				buildFollowers(player)
			end
			onChanged(player)
			return
		end
	end
end

-- Equipped pets that can fight, with the floating part for each.
function PetService.getFighters(player)
	local list = {}
	local parts = followers[player] or {}
	for i, pet in PetService.equipped(player) do
		local fighter = Powers.totalBoosts({ pet }).fighters[1]
		if fighter and parts[i] then
			fighter.part = parts[i].part
			table.insert(list, fighter)
		end
	end
	return list
end

-- Adds a specific pet (Starter Pack, rewards). Skips the inventory cap.
function PetService.grantPet(player, petName)
	local data = DataService.get(player)
	if not data or not Pets.ByName[petName] then
		return
	end
	ensureData(data)
	local pet = { id = HttpService:GenerateGUID(false), name = petName, shiny = false, equipped = false }
	table.insert(data.pets, pet)
	data.petIndex[petName] = true
	if #PetService.equipped(player) < PetService.slots(player) then
		pet.equipped = true
		buildFollowers(player)
	end
	onChanged(player)
end

function PetService.grantPower(player, powerName)
	local data = DataService.get(player)
	if not data or not Powers.ByName[powerName] then
		return
	end
	ensureData(data)
	data.powers[powerName] = (data.powers[powerName] or 0) + 1
	data.powerIndex[powerName] = true
	onChanged(player)
end

function PetService.view(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	ensureData(data)
	local list = {}
	for _, pet in data.pets do
		local info = Pets.ByName[pet.name]
		table.insert(list, {
			id = pet.id,
			name = pet.name,
			shiny = pet.shiny,
			equipped = pet.equipped,
			rarity = info and info.rarity or "Common",
			describe = Pets.describe(pet.name, pet.shiny),
			power = pet.power,
		})
	end
	local powerIndexCount = 0
	for _ in data.powerIndex do
		powerIndexCount += 1
	end
	local indexCount = 0
	for _ in data.petIndex do
		indexCount += 1
	end
	local boosts = PetService.getBoosts(player)
	return {
		list = list,
		slots = PetService.slots(player),
		indexCount = indexCount,
		indexTotal = #Pets.List * 2, -- every pet, normal and Shiny
		growSpeed = boosts.growSpeed,
		guard = boosts.guard,
		bugShells = data.bugShells,
		powers = data.powers,
		powerIndexCount = powerIndexCount,
		powerIndexTotal = #Powers.List,
	}
end

function PetService.addPlayer(player)
	local data = DataService.get(player)
	if data then
		ensureData(data)
	end
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		buildFollowers(player)
	end)
	buildFollowers(player)
end

function PetService.removePlayer(player)
	clearFollowers(player)
end

function PetService.start(deps)
	DataService = deps.DataService
	onChanged = deps.onChanged
	notify = deps.notify
	announce = deps.announce
	track = deps.track

	folder = Instance.new("Folder")
	folder.Name = "Pets"
	folder.Parent = workspace

	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		for player, list in followers do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				for i, f in list do
					local angle = f.angle + t * 0.6
					local bob = math.sin(t * 3 + i) * 0.4
					local target = root.Position + Vector3.new(math.cos(angle) * 5, 0.5 + bob, math.sin(angle) * 5)
					local current = f.part.Position
					local nextPos = current:Lerp(target, math.clamp(dt * 8, 0, 1))
					if (target - current).Magnitude > 40 then
						nextPos = target -- teleported: snap
					end
					f.part.CFrame = CFrame.lookAt(nextPos, nextPos + root.CFrame.LookVector)
				end
			end
		end
	end)
end

return PetService
