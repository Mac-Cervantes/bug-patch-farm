-- Dance fever: while the Boogie Man boss is out, everyone near the fight
-- dances whenever they stand still. Walking, jumping and fighting all work
-- as normal; the dance simply starts again when you stop. Uses Roblox's own
-- built-in dances (every avatar has them), so no animation assets.

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local ARENA = Vector3.new(0, 0, 60) -- where bosses stand (see BossService)
local RANGE = 90
local DANCES = { "dance", "dance2", "dance3" }
local rng = Random.new()
local dancingUntil = 0

while true do
	task.wait(0.5)
	if workspace:GetAttribute("DanceFever") ~= true then
		dancingUntil = 0
		continue
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 or (root.Position - ARENA).Magnitude > RANGE then
		continue
	end
	if humanoid.MoveDirection.Magnitude > 0.05 then
		dancingUntil = 0 -- moving stops the dance; start again when they stop
	elseif os.clock() >= dancingUntil then
		dancingUntil = os.clock() + 6
		pcall(function()
			humanoid:PlayEmote(DANCES[rng:NextInteger(1, #DANCES)])
		end)
	end
end
