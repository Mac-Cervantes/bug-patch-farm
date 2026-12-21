-- The abandoned garden in the Wilds: now and then, a player standing near
-- it hears a faint child's laugh. It plays only on that player's device, so
-- nobody else hears it, and it is rare enough to make them wonder.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local rng = Random.new()
local NEAR = 45 -- studs from the garden's middle
local nextLaugh = 0

while true do
	task.wait(2)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local heart = CollectionService:GetTagged("AbandonedGarden")[1]
	if root and heart and (heart.Position - root.Position).Magnitude < NEAR then
		local now = os.clock()
		if nextLaugh == 0 then
			nextLaugh = now + rng:NextNumber(6, 20) -- not the moment they arrive
		elseif now >= nextLaugh then
			nextLaugh = now + rng:NextNumber(25, 70)
			local sounds = {}
			for _, child in heart:GetChildren() do
				if child:IsA("Sound") then
					table.insert(sounds, child)
				end
			end
			local sound = sounds[rng:NextInteger(1, math.max(1, #sounds))]
			if sound then
				sound.PlaybackSpeed = rng:NextNumber(0.9, 1.1)
				sound:Play()
			end
		end
	else
		nextLaugh = 0
	end
end
