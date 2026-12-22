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
local Abilities = require(ReplicatedStorage.Shared.Abilities)
local PetModels = require(ReplicatedStorage.Shared.PetModels)

local PetService = {}

local rng = Random.new()
local DataService, onChanged, notify, announce, track
local followers = {} -- [Player] = { {part, offsetAngle} }
local folder

local BIG_RARITIES = { Legendary = true, Mythic = true }
local RARITY_RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }

-- Saves from when three pets could be out at once: the best one stays out and
-- the rest wait in the Pets menu.
local function putExtrasAway(data)
	local out = {}
	for _, pet in data.pets do
		if pet.equipped then
			table.insert(out, pet)
		end
	end
	if #out <= Pets.BaseSlots then
		return
	end
	local function rank(pet)
		local info = Pets.ByName[pet.name]
		return (info and RARITY_RANK[info.rarity] or 0) + (pet.shiny and 0.5 or 0)
	end
	table.sort(out, function(a, b)
		return rank(a) > rank(b)
	end)
	for i = Pets.BaseSlots + 1, #out do
		out[i].equipped = false
	end
end

local function ensureData(data)
	data.pets = data.pets or {} -- list of { id, name, shiny, equipped }
	data.petIndex = data.petIndex or {} -- ["Bunny"] = true, ["Bunny:Shiny"] = true
	data.bugShells = data.bugShells or 0
	data.powers = data.powers or {} -- [powerName] = count not on a pet
	data.powerIndex = data.powerIndex or {} -- [powerName] = true
	for _, pet in data.pets do -- pets from before Abilities existed get one now
		if not pet.ability or not Abilities.ByName[pet.ability] then
			pet.ability = Abilities.roll(rng)
		end
	end
	putExtrasAway(data)
	return data
end

function PetService.slots(_player)
	return Pets.BaseSlots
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

-- Pet roles + Powers + Abilities of everything equipped.
function PetService.getBoosts(player)
	local equipped = PetService.equipped(player)
	local boosts = Powers.totalBoosts(equipped)
	local extra = Abilities.total(equipped)
	boosts.growSpeed += extra.grow
	if extra.luck > 0 then
		boosts.luck.All = (boosts.luck.All or 1) * (1 + extra.luck)
	end
	boosts.sell = extra.sell
	boosts.speed = extra.speed
	return boosts
end

local BASE_WALK_SPEED = 16
-- Riding: Legendary and Mythic pets grow giant and carry their owner.
local RIDE_RARITIES = { Legendary = true, Mythic = true }
local RIDE_SCALE = 3
local RIDE_LIFT = 4 -- studs the rider is raised
local RIDE_SPEED = 1.5 -- walk speed multiplier while riding
local riding = {} -- [Player] = { follower, humanoid, hipHeight }

local function applySpeed(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local ride = riding[player]
		humanoid.WalkSpeed = BASE_WALK_SPEED * (1 + PetService.getBoosts(player).speed) * ((ride and ride.humanoid == humanoid) and RIDE_SPEED or 1)
	end
end

PetService.refreshSpeed = applySpeed

local function resize(follower, scale)
	-- The pet is one root part with welded pieces; scale it as a model.
	local ok, err = pcall(function()
		follower.model:ScaleTo(scale)
	end)
	if not ok then
		warn("[Pets] could not resize pet:", err)
	end
end

local function stopRiding(player)
	local ride = riding[player]
	if not ride then
		return
	end
	riding[player] = nil
	if ride.humanoid.Parent then
		ride.humanoid.HipHeight = ride.hipHeight
	end
	if ride.follower.part.Parent then
		resize(ride.follower, 1)
		ride.follower.prompt.ActionText = "Ride"
	end
	applySpeed(player)
end

local function toggleRide(player, follower)
	local ride = riding[player]
	if ride then
		local same = ride.follower == follower
		stopRiding(player)
		if same then
			return
		end
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	riding[player] = { follower = follower, humanoid = humanoid, hipHeight = humanoid.HipHeight }
	humanoid.HipHeight += RIDE_LIFT
	resize(follower, RIDE_SCALE)
	follower.prompt.ActionText = "Hop off"
	applySpeed(player)
end

-- Rancher Roy's rotating egg stock --------------------------------------
local eggStock = {} -- [eggName] = eggs per player this restock
local eggLeft = {} -- [Player] = { [eggName] = eggs left }
local eggRestockAt = 0

local function rollEggStock()
	local stock = {}
	local weekend = GameConfig.isSwarmWeekend(os.time())
	for _, egg in Pets.Eggs do
		local rule = Pets.Stock[egg.name]
		if rule and (not egg.weekendOnly or weekend) and rng:NextNumber() < rule[1] then
			stock[egg.name] = rng:NextInteger(rule[2], rule[3])
		end
	end
	return stock
end

local function resetEggs(player)
	eggLeft[player] = table.clone(eggStock)
end

local function restockEggs()
	eggStock = rollEggStock()
	eggRestockAt = os.time() + GameConfig.RestockSeconds
	local rarest = nil
	for name in eggStock do
		local chance = Pets.Stock[name][1]
		if chance <= 0.3 and (not rarest or chance < Pets.Stock[rarest][1]) then
			rarest = name
		end
	end
	for _, player in Players:GetPlayers() do
		resetEggs(player)
		onChanged(player)
		if rarest then
			notify(player, ("Rancher Roy has a %s today!"):format(rarest), Pets.EggByName[rarest].color)
		end
	end
end

-- Followers ------------------------------------------------------------
local function clearFollowers(player)
	stopRiding(player)
	for _, f in followers[player] or {} do
		f.model:Destroy()
		if f.anchor then
			f.anchor:Destroy()
		end
	end
	followers[player] = nil
end

local function buildFollowers(player)
	clearFollowers(player)
	local list = {}
	local equipped = PetService.equipped(player)
	for i, pet in equipped do
		local info = Pets.ByName[pet.name]
		-- A little animal built from parts (see PetModels); falls back to a ball.
		local built, part = pcall(PetModels.build, pet.name, pet.shiny)
		if not built or typeof(part) ~= "Instance" then
			part = Instance.new("Part")
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.new(2, 2, 2)
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Color = info.color
		end
		part.Name = player.Name .. "_" .. pet.name
		-- The owner's face floats over the pet, like the big badge over their
		-- garden. It only shows from close up, so it never clutters the view.
		local gui = Instance.new("BillboardGui")
		gui.Name = "OwnerFace"
		gui.Size = UDim2.fromScale(1.7, 1.7)
		gui.StudsOffset = Vector3.new(0, 2.6, 0)
		gui.MaxDistance = 22
		local face = Instance.new("ImageLabel")
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = Color3.fromRGB(255, 240, 190)
		face.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(player.UserId)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = face
		local ring = Instance.new("UIStroke")
		ring.Thickness = 3
		ring.Color = Seeds.RarityColors[info.rarity] or Color3.fromRGB(255, 215, 0) -- ring shows the pet's rarity
		ring.Parent = face
		face.Parent = gui
		gui.Parent = part
		local power = pet.power and Powers.ByName[pet.power]
		if power then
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
		if PetService.dress then
			pcall(PetService.dress, player, part) -- hats, glasses and capes
		end
		-- Wrapped in a model so a ridden pet can be scaled up as one piece.
		local model = Instance.new("Model")
		model.Name = part.Name
		part.Parent = model
		model.PrimaryPart = part
		model.Parent = folder
		local follower = { part = part, model = model, slot = i }
		-- Pets are pulled along by the player's own device (see attach), which
		-- is what makes them glide instead of stutter.
		local grip = Instance.new("Attachment")
		grip.Name = "Grip"
		grip.Parent = part
		follower.grip = grip
		if RIDE_RARITIES[info.rarity] then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Ride"
			prompt.ObjectText = pet.name
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.Parent = part
			follower.prompt = prompt
			prompt.Triggered:Connect(function(who)
				if who == player then
					toggleRide(player, follower)
				else
					notify(who, "Only the owner can ride this pet.")
				end
			end)
		end
		table.insert(list, follower)
	end
	followers[player] = list
	applySpeed(player) -- equipped pets changed, so the walk-speed bonus may have too
end

-- Where each equipped pet walks: at the owner's heel, close enough that it
-- is obvious whose pet it is. Offsets are from the middle of the character.
local HEEL = {
	Vector3.new(-3.5, -1.4, 2.5),
	Vector3.new(3.5, -1.4, 2.5),
	Vector3.new(0, -1.4, 5),
	Vector3.new(-3.5, -1.4, 6.5),
	Vector3.new(3.5, -1.4, 6.5),
}

-- While its owner is in a fight (a swarm, a boss or wolves) each pet tucks
-- in right beside them instead of trailing behind (Mac, 2026-12-21).
local FIGHT = {
	Vector3.new(-2.4, -1.4, -0.5),
	Vector3.new(2.4, -1.4, -0.5),
	Vector3.new(0, -1.4, 2.4),
	Vector3.new(-3.6, -1.4, 1.6),
	Vector3.new(3.6, -1.4, 1.6),
}
local fightingUntil = {} -- [Player] = os.clock() time the pets relax again

-- Ties a pet to its owner's character with constraints and hands its physics
-- to the owner's device. The pet then moves every frame on their screen
-- instead of waiting for the server, so it follows smoothly.
local function attach(player, follower, root)
	if follower.anchor then
		follower.anchor:Destroy()
	end
	local anchor = Instance.new("Attachment")
	anchor.Name = "PetSpot"
	anchor.Position = HEEL[(follower.slot - 1) % #HEEL + 1]
	anchor.Parent = root
	follower.anchor = anchor
	follower.root = root
	for _, name in { "Pull", "Turn" } do
		local old = follower.part:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local pull = Instance.new("AlignPosition")
	pull.Name = "Pull"
	pull.Attachment0 = follower.grip
	pull.Attachment1 = anchor
	pull.MaxForce = 1e6
	pull.MaxVelocity = 80
	pull.Responsiveness = 18
	pull.Parent = follower.part
	local turn = Instance.new("AlignOrientation")
	turn.Name = "Turn"
	turn.Attachment0 = follower.grip
	turn.Attachment1 = anchor
	turn.MaxTorque = 1e6
	turn.Responsiveness = 18
	turn.Parent = follower.part
	follower.part.CFrame = root.CFrame * CFrame.new(anchor.Position)
	follower.part.Anchored = false
	pcall(function()
		follower.part:SetNetworkOwner(player)
	end)
end

function PetService.refreshFollowers(player)
	buildFollowers(player)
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
-- force = true for Robux eggs: already paid for, so a full inventory must not block it.
function PetService.hatch(player, eggName, free, force)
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
	if #data.pets >= Pets.MaxInventory and not force then
		return false, "Your pet inventory is full. Release some pets first."
	end
	if not free then
		local left = eggLeft[player] and eggLeft[player][eggName] or 0
		if left <= 0 then
			return false, "Sold out! Rancher Roy gets new eggs soon."
		end
		local paid, err = pay(data, egg)
		if not paid then
			return false, err
		end
		eggLeft[player][eggName] = left - 1
		track(player, "hatch", 1)
	end

	local petName = Pets.rollEgg(egg, rng)
	local shiny = rng:NextNumber() < Pets.ShinyChance
	local pet = { id = HttpService:GenerateGUID(false), name = petName, shiny = shiny, equipped = false, ability = Abilities.roll(rng) }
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
	if PetService.onHatch then
		task.spawn(PetService.onHatch, player, info.rarity)
	end
	local born = Abilities.ByName[pet.ability]
	return true, {
		kind = "pet",
		name = petName,
		shiny = shiny,
		rarity = info.rarity,
		isNew = isNew,
		describe = ("%s: %s"):format(born.name, born.text),
	}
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
			else
				-- Only one pet is out at a time, so this one swaps in.
				for _, other in data.pets do
					other.equipped = false
				end
				pet.equipped = true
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

-- Pet Gym: Coach Flex swaps a pet's Ability for a new random one, for Coins.
function PetService.train(player, petId)
	local data = DataService.get(player)
	if not data or typeof(petId) ~= "string" then
		return false, "Pick a pet."
	end
	for _, pet in ensureData(data).pets do
		if pet.id == petId then
			local info = Pets.ByName[pet.name]
			local cost = Abilities.TrainCost[info and info.rarity or "Common"] or 250
			if data.coins < cost then
				return false, ("You need %d Coins."):format(cost)
			end
			data.coins -= cost
			pet.ability = Abilities.roll(rng, pet.ability)
			local ability = Abilities.ByName[pet.ability]
			if ability.tier >= 3 then
				announce(("%s's %s learned %s!"):format(player.DisplayName, pet.name, ability.name), Abilities.TierColors[3])
			end
			if pet.equipped then
				applySpeed(player)
			end
			onChanged(player)
			return true, { name = ability.name, text = ability.text, tier = ability.tier }
		end
	end
	return false, "Pick a pet."
end

-- Equipped pets that can fight, with the floating part for each.
function PetService.getFighters(player)
	fightingUntil[player] = os.clock() + 2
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
-- `abilityName` fixes the pet's Ability (used for anything bought with
-- Robux, so a purchase never has a random part).
function PetService.grantPet(player, petName, abilityName)
	local data = DataService.get(player)
	if not data or not Pets.ByName[petName] then
		return
	end
	ensureData(data)
	local ability = abilityName and Abilities.ByName[abilityName] and abilityName or Abilities.roll(rng)
	local pet = { id = HttpService:GenerateGUID(false), name = petName, shiny = false, equipped = false, ability = ability }
	table.insert(data.pets, pet)
	data.petIndex[petName] = true
	if #PetService.equipped(player) < PetService.slots(player) then
		pet.equipped = true
		buildFollowers(player)
	end
	onChanged(player)
end

-- Pets that can be picked with Robux: everything in a Coin egg.
local pickable = {}
for _, egg in Pets.Eggs do
	if egg.currency == "Coins" and not egg.weekendOnly then
		for _, entry in egg.odds do
			pickable[entry.pet] = true
		end
	end
end
function PetService.canPick(petName)
	return typeof(petName) == "string" and pickable[petName] == true and Pets.ByName[petName].boss == nil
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
			ability = pet.ability,
			trainCost = Abilities.TrainCost[info and info.rarity or "Common"] or 250,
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
	local shopItems = {}
	-- Every egg is listed. Ones that did not roll into this restock show as sold out.
	for _, egg in Pets.Eggs do
		local inStock = eggStock[egg.name] ~= nil
		table.insert(shopItems, {
			name = egg.name,
			inStock = inStock,
			left = inStock and (eggLeft[player] and eggLeft[player][egg.name]) or 0,
		})
	end
	return {
		shop = { items = shopItems, restockAt = eggRestockAt },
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
	resetEggs(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		buildFollowers(player)
	end)
	buildFollowers(player)
end

function PetService.removePlayer(player)
	fightingUntil[player] = nil
	clearFollowers(player)
	eggLeft[player] = nil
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

	eggStock = rollEggStock()
	eggRestockAt = os.time() + GameConfig.RestockSeconds
	task.spawn(function()
		while true do
			task.wait(math.max(1, eggRestockAt - os.time()))
			restockEggs()
		end
	end)

	-- Pets follow by themselves once attached. This loop only (re)attaches
	-- them when a character appears or respawns, moves the pet being ridden
	-- under its rider, and rescues any pet that got left far behind.
	RunService.Heartbeat:Connect(function()
		for player, list in followers do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local ride = riding[player]
			if ride and (not root or ride.humanoid.Parent ~= character or ride.humanoid.Health <= 0) then
				stopRiding(player) -- the rider respawned
				ride = nil
			end
			for _, f in list do
				if not root then
					f.part.Anchored = true -- wait in place until the owner is back
					f.root = nil
					continue
				end
				if f.root ~= root or not f.anchor or f.anchor.Parent ~= root then
					attach(player, f, root)
				end
				local spots = (fightingUntil[player] or 0) > os.clock() and FIGHT or HEEL
				local spot = spots[(f.slot - 1) % #spots + 1]
				if ride and ride.follower == f then
					spot = Vector3.new(0, -(RIDE_LIFT + 0.5), 0) -- right under the rider
				end
				if f.anchor.Position ~= spot then
					f.anchor.Position = spot
				end
				if (f.part.Position - root.Position).Magnitude > 60 then
					f.part.CFrame = root.CFrame * CFrame.new(spot) -- teleported: catch up at once
				end
			end
		end
	end)
end

return PetService
