-- Slowly turns the items in the mall's window displays. Done on each
-- player's own device so the turning is perfectly smooth.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local items = {}
local function add(item)
	if item:IsA("BasePart") then
		items[item] = item.Position
	end
end
for _, item in CollectionService:GetTagged("WindowSpin") do
	add(item)
end
CollectionService:GetInstanceAddedSignal("WindowSpin"):Connect(add)
CollectionService:GetInstanceRemovedSignal("WindowSpin"):Connect(function(item)
	items[item] = nil
end)

local angle = 0
RunService.RenderStepped:Connect(function(dt)
	angle = (angle + dt * 1.2) % (math.pi * 2)
	local bob = math.sin(angle * 2) * 0.15
	for item, home in items do
		item.CFrame = CFrame.new(home + Vector3.new(0, bob, 0)) * CFrame.Angles(0, angle, 0)
	end
end)
