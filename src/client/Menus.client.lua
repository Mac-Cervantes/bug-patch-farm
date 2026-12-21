-- Keeps the menus tidy, for every HUD script at once:
--   * Opening a window closes the windows of every other menu, so menus
--     never pile up on top of each other.
--   * While a window is open the screen behind it dims, and tapping the dim
--     area closes the window.
--   * Windows pop in with a small bounce.
--
-- A "window" is any centred panel in one of the game's HUDs (they are all
-- built with Position = 0.5, 0.5 anchored offsets), so new windows are picked
-- up without registering them here.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local HUDS = { FarmHud = true, PetsHud = true, SwarmHud = true, DailyHud = true }

local windows = {}
local closing = false

-- Dim layer behind the open window.
local shadeGui = Instance.new("ScreenGui")
shadeGui.Name = "MenuShade"
shadeGui.ResetOnSpawn = false
shadeGui.IgnoreGuiInset = true
shadeGui.DisplayOrder = -1 -- under the HUDs, so it never covers a window
local shade = Instance.new("TextButton")
shade.Size = UDim2.fromScale(1, 1)
shade.BackgroundColor3 = Color3.new(0, 0, 0)
shade.BackgroundTransparency = 1
shade.AutoButtonColor = false
shade.Text = ""
shade.Visible = false
shade.Parent = shadeGui
shadeGui.Parent = playerGui

local function anyOpen()
	for window in windows do
		if window.Visible and window.Parent then
			return true
		end
	end
	return false
end

local function closeAll(except)
	closing = true
	for window in windows do
		-- A window may open a smaller one on top of itself (the egg window over
		-- Rancher Roy's list, the Power picker over Pets), so windows from the
		-- same HUD are left alone.
		local sameHud = except ~= nil and window.Parent == except.Parent
		if window ~= except and window.Visible and not sameHud then
			window.Visible = false
		end
	end
	closing = false
end

local function refreshShade()
	local open = anyOpen()
	if open and not shade.Visible then
		shade.Visible = true
		TweenService:Create(shade, TweenInfo.new(0.15), { BackgroundTransparency = 0.55 }):Play()
	elseif not open and shade.Visible then
		shade.Visible = false
		shade.BackgroundTransparency = 1
	end
end

shade.Activated:Connect(function()
	closeAll(nil)
	refreshShade()
end)

local function isWindow(frame)
	if not frame:IsA("Frame") then
		return false
	end
	local position, size = frame.Position, frame.Size
	-- Centred, fixed-size panel at least as big as a small dialog.
	return position.X.Scale == 0.5 and position.Y.Scale == 0.5 and size.X.Scale == 0 and size.X.Offset >= 300 and size.Y.Offset >= 300
end

local function watch(frame)
	if windows[frame] or not isWindow(frame) then
		return
	end
	windows[frame] = true
	local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = frame
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible and not closing then
			closeAll(frame)
			scale.Scale = 0.85
			TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		refreshShade()
	end)
end

local function watchHud(hud)
	if not hud:IsA("ScreenGui") or not HUDS[hud.Name] then
		return
	end
	for _, child in hud:GetChildren() do
		watch(child)
	end
	hud.ChildAdded:Connect(function(child)
		task.defer(watch, child) -- after its Position and Size are set
	end)
end

for _, hud in playerGui:GetChildren() do
	watchHud(hud)
end
playerGui.ChildAdded:Connect(function(hud)
	task.defer(watchHud, hud)
end)
refreshShade()

-- The opening ---------------------------------------------------------------
-- A brand new player sees only what they need: the left menu column and the
-- weapon bar (anything marked with the "SideMenu" attribute) stay hidden until
-- the first bug attack is beaten. The server owns the "Opening" attribute.
do
	local player = Players.LocalPlayer
	local LONGEST = 150 -- seconds; the menus always come back by then
	local hidden = {}
	local expired = false

	local function check(object)
		if object:IsA("GuiObject") and object:GetAttribute("SideMenu") and object.Visible then
			hidden[object] = true
			object.Visible = false
		end
	end
	local function refresh()
		if player:GetAttribute("Opening") == true and not expired then
			for _, object in playerGui:GetDescendants() do
				check(object)
			end
		else
			for object in hidden do
				object.Visible = true
			end
			table.clear(hidden)
		end
	end
	player:GetAttributeChangedSignal("Opening"):Connect(refresh)
	playerGui.DescendantAdded:Connect(function(object)
		if player:GetAttribute("Opening") == true and not expired then
			check(object)
		end
	end)
	task.delay(LONGEST, function()
		expired = true
		refresh()
	end)
	refresh()
end
