-- Slowly turns the items in the mall's window displays. Done on each
-- player's own device so the turning is perfectly smooth.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local items = {}
local models = {} -- [Model] = where it stands
local function add(item)
	if item:IsA("BasePart") then
		items[item] = item.Position
	elseif item:IsA("Model") then
		models[item] = item:GetPivot().Position
	end
end
for _, item in CollectionService:GetTagged("WindowSpin") do
	add(item)
end
CollectionService:GetInstanceAddedSignal("WindowSpin"):Connect(add)
CollectionService:GetInstanceRemovedSignal("WindowSpin"):Connect(function(item)
	items[item] = nil
	models[item] = nil
end)

local angle = 0
RunService.RenderStepped:Connect(function(dt)
	angle = (angle + dt * 1.2) % (math.pi * 2)
	local bob = math.sin(angle * 2) * 0.15
	for item, home in items do
		item.CFrame = CFrame.new(home + Vector3.new(0, bob, 0)) * CFrame.Angles(0, angle, 0)
	end
	for model, home in models do
		model:PivotTo(CFrame.new(home) * CFrame.Angles(0, angle, 0))
	end
end)

-- The countdown on every case: when the next item goes on display.
local timers = {}
for _, label in CollectionService:GetTagged("DealTimer") do
	timers[label] = true
end
CollectionService:GetInstanceAddedSignal("DealTimer"):Connect(function(label)
	timers[label] = true
end)
CollectionService:GetInstanceRemovedSignal("DealTimer"):Connect(function(label)
	timers[label] = nil
end)
task.spawn(function()
	while true do
		local changeAt = workspace:GetAttribute("DealChangeAt")
		local text = "Next item soon"
		if typeof(changeAt) == "number" then
			local left = math.max(0, math.floor(changeAt - workspace:GetServerTimeNow()))
			text = ("Next item in %d:%02d"):format(left // 60, left % 60)
		end
		for label in timers do
			label.Text = text
		end
		task.wait(1)
	end
end)
