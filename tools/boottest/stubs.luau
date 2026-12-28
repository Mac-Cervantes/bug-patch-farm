-- Minimal Roblox stand-ins, enough to run the server's startup and a player join.
local V = {}
local function v3(x, y, z) if DEADLINE and os.clock() > DEADLINE then print('STUCK', debug.traceback()) DEADLINE = os.clock() + 5 end return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, _t = "Vector3" }, V) end
V.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z)
	elseif k == "Unit" then local m = math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) if m == 0 then return v3() end return v3(t.X / m, t.Y / m, t.Z / m)
	elseif k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
	elseif k == "Cross" then return function(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
	elseif k == "Lerp" then return function(a, b, s) return v3(a.X + (b.X - a.X) * s, a.Y + (b.Y - a.Y) * s, a.Z + (b.Z - a.Z) * s) end
	elseif k == "FuzzyEq" then return function() return false end end
	error("Vector3 has no member " .. tostring(k), 2)
end
V.__add = function(a, b) assert(getmetatable(a) == V and getmetatable(b) == V, "Vector3 + non-Vector3") return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) assert(getmetatable(a) == V and getmetatable(b) == V, "Vector3 - non-Vector3") return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) elseif type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end assert(getmetatable(a) == V and getmetatable(b) == V) return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
V.__div = function(a, b) if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
V.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1) }

local C = {}
local function cf(p) return setmetatable({ Position = p or v3(), _t = "CFrame" }, C) end
C.__index = function(t, k)
	local p = rawget(t, "Position")
	if k == "X" then return p.X elseif k == "Y" then return p.Y elseif k == "Z" then return p.Z
	elseif k == "LookVector" then return v3(0, 0, -1) elseif k == "RightVector" then return v3(1, 0, 0) elseif k == "UpVector" then return v3(0, 1, 0)
	elseif k == "Rotation" then return cf()
	elseif k == "Inverse" then return function(s) return cf(-s.Position) end
	elseif k == "Lerp" then return function(s, o, a) return cf(s.Position:Lerp(o.Position, a)) end
	elseif k == "ToWorldSpace" then return function(s, o) return cf(s.Position + o.Position) end
	elseif k == "ToObjectSpace" then return function(s, o) return cf(o.Position - s.Position) end
	elseif k == "PointToWorldSpace" then return function(s, v) return s.Position + v end
	elseif k == "PointToObjectSpace" then return function(s, v) return v - s.Position end
	elseif k == "VectorToWorldSpace" then return function(s, v) return v end
	elseif k == "ToEulerAnglesYXZ" or k == "ToOrientation" then return function() return 0, 0, 0 end end
	error("CFrame has no member " .. tostring(k), 2)
end
C.__mul = function(a, b) assert(getmetatable(a) == C, "CFrame * : left side is not a CFrame") if getmetatable(b) == C then return cf(a.Position + b.Position) elseif getmetatable(b) == V then return a.Position + b end error("CFrame * bad right side", 2) end
C.__add = function(a, b) assert(getmetatable(a) == C and getmetatable(b) == V, "CFrame + needs a Vector3") return cf(a.Position + b) end
C.__sub = function(a, b) assert(getmetatable(a) == C and getmetatable(b) == V, "CFrame - needs a Vector3") return cf(a.Position - b) end
CFrame = {
	new = function(a, b, c) if a == nil then return cf() elseif type(a) == "number" then assert(type(b) == "number" and type(c) == "number", "CFrame.new numbers") return cf(v3(a, b, c)) end assert(getmetatable(a) == V, "CFrame.new needs a Vector3") return cf(a) end,
	Angles = function(a, b, c) assert(type(a) == "number" and type(b) == "number" and type(c) == "number", "CFrame.Angles needs 3 numbers") return cf() end,
	lookAt = function(a, b) assert(getmetatable(a) == V and getmetatable(b) == V, "CFrame.lookAt needs Vector3s") return cf(a) end,
	fromMatrix = function(a, x, y, z) for _, v in { a, x, y, z } do assert(getmetatable(v) == V, "CFrame.fromMatrix needs Vector3s") end return cf(a) end,
	identity = cf(),
}
CFrame.fromEulerAnglesYXZ = CFrame.Angles
CFrame.fromOrientation = CFrame.Angles
CFrame.fromAxisAngle = function() return cf() end

local K = {}
K.__index = K
local function col(r, g, b) return setmetatable({ R = r, G = g, B = b, _t = "Color3" }, K) end
function K:Lerp(o, t) assert(getmetatable(o) == K, "Color3:Lerp needs a Color3") return col(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end
function K:ToHSV() return 0, 0, 1 end
Color3 = { new = function(r, g, b) return col(r or 0, g or 0, b or 0) end, fromRGB = function(r, g, b) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "Color3.fromRGB needs 3 numbers") return col(r / 255, g / 255, b / 255) end, fromHSV = function(h, s, v) return col(v, v, v) end }

local function tagged(tag) return function(...) return { _t = tag, args = { ... } } end end
UDim2 = { new = tagged("UDim2"), fromScale = tagged("UDim2"), fromOffset = tagged("UDim2") }
UDim = { new = tagged("UDim") }
Vector2 = { new = function(x, y) return { _t = "Vector2", X = x or 0, Y = y or 0 } end }
NumberRange = { new = tagged("NumberRange") }
NumberSequence = { new = tagged("NumberSequence") }
NumberSequenceKeypoint = { new = tagged("NumberSequenceKeypoint") }
ColorSequence = { new = tagged("ColorSequence") }
ColorSequenceKeypoint = { new = tagged("ColorSequenceKeypoint") }
TweenInfo = { new = tagged("TweenInfo") }
BrickColor = { new = tagged("BrickColor") }
Rect = { new = tagged("Rect") }
Font = { new = tagged("Font"), fromEnum = tagged("Font") }
RaycastParams = { new = function() return { _t = "RaycastParams" } end }
OverlapParams = { new = function() return { _t = "OverlapParams" } end }
Random = { new = function() return { NextNumber = function(_, a, b) if a then return a + (b - a) * math.random() end return math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, j) return { _t = "EnumItem", Name = j, EnumType = k } end, __call = function() return {} end }) end })

WARNINGS = {}
warn = function(...) local parts = {} for _, x in { ... } do table.insert(parts, tostring(x)) end local line = table.concat(parts, " ") table.insert(WARNINGS, line) print("WARN", line) end

-- Signals remember what was connected so the test can fire them.
local function signal()
	local s = { handlers = {} }
	function s:Connect(fn) assert(type(fn) == "function", "Connect needs a function") table.insert(self.handlers, fn) return { Disconnect = function() end, Connected = true } end
	function s:Once(fn) return self:Connect(fn) end
	function s:Wait() end
	function s:Fire(...) if DEADLINE and os.clock() > DEADLINE then print('STUCKFIRE', debug.traceback()) DEADLINE = os.clock() + 5 end for _, fn in self.handlers do fn(...) end end
	return s
end
SIGNAL = signal

local PARTS = { Part = true, WedgePart = true, Seat = true, SpawnLocation = true, MeshPart = true, TrussPart = true, CornerWedgePart = true }
local I = {}
local methods = {}
function methods:Destroy() local p = rawget(self, "_parent") if p then local i = table.find(p._children, self) if i then table.remove(p._children, i) end end rawset(self, "_parent", nil) rawset(self, "_dead", true) end
function methods:Clone() local c = Instance.new(self.ClassName) for k, v in self._props do c._props[k] = v end return c end
function methods:GetChildren() return table.clone(self._children) end
function methods:GetDescendants() local out = {} local function walk(n) for _, c in n._children do table.insert(out, c) walk(c) end end walk(self) return out end
function methods:FindFirstChild(name) for _, c in self._children do if c._props.Name == name then return c end end return nil end
function methods:WaitForChild(name) local c = self:FindFirstChild(name) if not c then error("WaitForChild would wait forever for " .. tostring(name), 2) end return c end
function methods:FindFirstChildOfClass(cls) for _, c in self._children do if c.ClassName == cls then return c end end return nil end
function methods:FindFirstChildWhichIsA(cls, deep) for _, c in (deep and self:GetDescendants() or self._children) do if c:IsA(cls) then return c end end return nil end
function methods:FindFirstAncestorOfClass() return nil end
function methods:IsA(cls) return cls == self.ClassName or cls == "Instance" or (cls == "BasePart" and PARTS[self.ClassName] == true) or (cls == "GuiObject" and (self.ClassName == "Frame" or self.ClassName == "TextLabel")) end
function methods:IsDescendantOf(o) local p = rawget(self, "_parent") while p do if p == o then return true end p = rawget(p, "_parent") end return false end
function methods:GetAttribute(k) return self._attrs[k] end
function methods:SetAttribute(k, v) self._attrs[k] = v end
function methods:GetPropertyChangedSignal() return signal() end
function methods:GetAttributeChangedSignal() return signal() end
function methods:PivotTo(c) assert(getmetatable(c) == C, "PivotTo needs a CFrame") end
function methods:GetPivot() return cf() end
function methods:ScaleTo() end
function methods:GetServerTimeNow() return os.time() end
function methods:GetMass() return 1 end
function methods:SetNetworkOwner() end
function methods:Emit() end
function methods:Play() end
function methods:Stop() end
function methods:FireClient(player) assert(player ~= nil, "FireClient needs a player") FIRED = (FIRED or 0) + 1 end
function methods:FireAllClients() end
function methods:Kick(msg) error("player was kicked: " .. tostring(msg)) end
function methods:IsFriendsWith() return false end
function methods:LoadCharacter() end
function methods:TakeDamage(n) assert(type(n) == 'number') DAMAGED = (DAMAGED or 0) + n end
function methods:MoveTo() end
function methods:ApplyDescription() end
function methods:GetAppliedDescription() return Instance.new("HumanoidDescription") end
function methods:AddAccessory() end
function methods:BreakJoints() end
function methods:PlayEmote() end
function methods:GetBoundingBox() return cf(), v3(4, 4, 4) end
function methods:GetExtentsSize() return v3(4, 4, 4) end
function methods:ClearAllChildren() self._children = {} end
local SIGNALS = { Triggered = true, Touched = true, OnServerEvent = true, MouseClick = true, Completed = true, CharacterAdded = true, CharacterAppearanceLoaded = true, CharacterRemoving = true, DescendantAdded = true, ChildAdded = true, Died = true, Changed = true, Activated = true, HealthChanged = true, AncestryChanged = true, Seated = true, PromptShown = true, Ended = true, Destroying = true }
local NILS = { Parent = true, PrimaryPart = true, Character = true, Team = true, Adornee = true, Part0 = true, Part1 = true, Attachment0 = true, Attachment1 = true, OnServerInvoke = true, SeatPart = true, Occupant = true, Value = true, Image = true, Text = true }
local DEFAULTS = { FloorMaterial = { _t = 'EnumItem', Name = 'Grass' }, Transparency = 0, Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, Massless = false, Anchored = false, CanCollide = true, Enabled = true, Visible = true, Brightness = 1, Range = 8, Volume = 0.5, Reflectance = 0, Rate = 10 }
I.__index = function(t, k)
	if DEADLINE and os.clock() > DEADLINE then print('STUCKIDX', k, debug.traceback()) DEADLINE = os.clock() + 5 end
	if methods[k] then return methods[k] end
	if k == "Parent" then return rawget(t, "_parent") end
	local props = rawget(t, "_props")
	local v = props[k]
	if v ~= nil then return v end
	if SIGNALS[k] then local s = signal() props[k] = s return s end
	for _, c in rawget(t, "_children") do if c._props.Name == k then return c end end
	if PARTS[t.ClassName] then
		if k == "Position" then return (props.CFrame or cf()).Position end
		if k == "CFrame" then return cf() end
		if k == "Size" then return v3(4, 1, 2) end
		if k == "Color" then return col(0.6, 0.6, 0.6) end
		if k == "Material" then return Enum.Material.Plastic end
		if k == "AssemblyLinearVelocity" then return v3() end
	end
	if k == "Name" then return t.ClassName end
	if DEFAULTS[k] ~= nil then return DEFAULTS[k] end
	if NILS[k] then return nil end
	error(("%s has no property or child %q"):format(t.ClassName, tostring(k)), 2)
end
I.__newindex = function(t, k, val)
	if rawget(t, "_dead") and k == "Parent" and val ~= nil then error("Parent set on a destroyed " .. t.ClassName, 2) end
	if k == "Parent" then
		local old = rawget(t, "_parent")
		if old then local i = table.find(old._children, t) if i then table.remove(old._children, i) end end
		rawset(t, "_parent", val)
		if val ~= nil then assert(type(val) == "table" and val._children, "Parent must be an Instance") table.insert(val._children, t) end
		return
	end
	local isPart = PARTS[t.ClassName]
	if isPart and k == "Size" then assert(getmetatable(val) == V and val.X > 0 and val.Y > 0 and val.Z > 0, "bad part Size") end
	if isPart and k == "Position" then assert(getmetatable(val) == V, "Position must be a Vector3") rawget(t, "_props").CFrame = cf(val) return end
	if k == "CFrame" then assert(getmetatable(val) == C, "CFrame must be a CFrame") end
	if isPart and k == "Color" then assert(getmetatable(val) == K, "Color must be a Color3") end
	if k == "Transparency" and isPart then assert(type(val) == "number", "Transparency must be a number") end
	if k == "Text" then assert(type(val) == "string", "Text must be a string, got " .. typeof(val)) end
	if k == "Shape" or k == "Material" then assert(type(val) == "table" and val._t == "EnumItem", k .. " must be an Enum") end
	if k == "StudsOffset" then assert(getmetatable(val) == V, "StudsOffset must be a Vector3") end
	rawget(t, "_props")[k] = val
end
COUNT = {}
Instance = { new = function(cls, parent)
	COUNT[cls] = (COUNT[cls] or 0) + 1 TOTAL = (TOTAL or 0) + 1 if TOTAL > 300000 then error('too many instances: ' .. cls, 2) end
	local o = setmetatable({ ClassName = cls, _children = {}, _props = {}, _attrs = {} }, I)
	if parent then o.Parent = parent end
	return o
end }
typeof = function(x)
	if type(x) == "table" then
		if getmetatable(x) == I then return "Instance" end
		if rawget(x, "_t") then return rawget(x, "_t") end
		if rawget(x, "handlers") then return "RBXScriptSignal" end
	end
	return type(x)
end

-- Services
workspace = Instance.new("Workspace")
workspace.Gravity = 196.2
workspace.CurrentCamera = Instance.new("Camera")
local services = {}
local function service(name) local s = Instance.new(name) services[name] = s return s end
PLAYERS = service("Players")
PLAYERS.PlayerAdded = signal()
PLAYERS.PlayerRemoving = signal()
PLAYERLIST = {}
PLAYERS.GetPlayers = function() return table.clone(PLAYERLIST) end
PLAYERS.GetPlayerByUserId = function(_, id) for _, p in PLAYERLIST do if p.UserId == id then return p end end return nil end
PLAYERS.GetPlayerFromCharacter = function() return nil end
PLAYERS.CreateHumanoidModelFromDescription = function()
	local rig = Instance.new("Model")
	for _, n in { "HumanoidRootPart", "Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand" } do
		local p = Instance.new("Part") p.Name = n p.Parent = rig
	end
	local h = Instance.new("Humanoid") h.Parent = rig
	return rig
end
PLAYERS.GetUserThumbnailAsync = function() return "", true end
local RS = service("ReplicatedStorage")
local SSS = service("ServerScriptService")
local run = service("RunService")
run.Heartbeat = signal() run.Stepped = signal() run.IsStudio = function() return false end run.IsServer = function() return true end
HEARTBEAT = run.Heartbeat
local tween = service("TweenService")
tween.Create = function(_, inst, info, goal) assert(getmetatable(inst) == I and type(info) == "table" and type(goal) == "table", "TweenService:Create arguments") local t = Instance.new("Tween") return t end
service("Debris").AddItem = function(_, inst, t) assert(getmetatable(inst) == I, "Debris:AddItem needs an Instance") end
local cs = service("CollectionService") cs.AddTag = function() end cs.GetTagged = function() return {} end cs.HasTag = function() return false end
local ps = service("PhysicsService") ps.RegisterCollisionGroup = function() end ps.CollisionGroupSetCollidable = function() end
local dss = service("DataStoreService")
dss.GetDataStore = function() return { GetAsync = function() return nil end, SetAsync = function() end, UpdateAsync = function() end } end
dss.GetOrderedDataStore = dss.GetDataStore
FUNNEL = {}
local analytics = service("AnalyticsService") analytics.LogOnboardingFunnelStepEvent = function(_, player, step, name) assert(type(step) == "number" and type(name) == "string") if player.Name == "Tester" then table.insert(FUNNEL, step .. " " .. name) end FUNNELALL = (FUNNELALL or "") .. player.Name .. ":" .. step .. " " end
local mps = service("MarketplaceService") mps.PromptProductPurchase = function() end mps.UserOwnsGamePassAsync = function() return false end mps.PromptGamePassPurchase = function() end mps.PromptGamePassPurchaseFinished = signal()
local pol = service("PolicyService") pol.GetPolicyInfoForPlayerAsync = function() return { ArePaidRandomItemsRestricted = false } end
local ads = service("AdService")
local soc = service("SocialService")
local teams = service("Teams")
local light = service("Lighting")
local ss = service("SoundService")
local http = service("HttpService") http.GenerateGUID = function() GUID = (GUID or 0) + 1 return "guid" .. GUID end http.JSONEncode = function() return "{}" end http.JSONDecode = function() return {} end
local ins = service("InsertService")
local bs = service("BadgeService") bs.AwardBadge = function() end
local ms = service("MessagingService") ms.SubscribeAsync = function() end ms.PublishAsync = function() end
local ts = service("TextService")
local pps = service("ProximityPromptService") pps.PromptTriggered = signal()
local ms2 = service("MemoryStoreService")
local st = service("StarterGui") service("StarterPlayer") service("ServerStorage") service("Chat") service("TextChatService") service("GroupService") service("LocalizationService") service("ContentProvider") service("MaterialService") service("Workspace")
game = setmetatable({ PlaceId = 1, JobId = "job", GameId = 1 }, { __index = function(_, k)
	if k == "GetService" then return function(_, name) local s = services[name] if not s then error("unknown service " .. tostring(name), 2) end return s end end
	if k == "BindToClose" then return function() end end
	if k == "IsLoaded" then return function() return true end end
	if services[k] then return services[k] end
	if k == "Workspace" then return workspace end
	error("game has no member " .. tostring(k), 2)
end })
services.Workspace = workspace

-- Spawned work is queued and run by the test, a few steps at a time, so
-- endless loops (while true do task.wait() ... end) stop at their first wait.
QUEUE = {}
WAITERS = {}
RESUME = nil
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then TASKERRORS = TASKERRORS or {} table.insert(TASKERRORS, tostring(err) .. "\n" .. debug.traceback(co)) print("TASK ERROR", err, debug.traceback(co)) end
end
RESUME = resume
task = {
	spawn = function(fn, ...) local co = type(fn) == "thread" and fn or coroutine.create(fn) resume(co, ...) return co end,
	defer = function(fn, ...) local co = coroutine.create(fn) resume(co, ...) return co end,
	delay = function(t, fn, ...) assert(type(t) == "number" and type(fn) == "function", "task.delay(seconds, function)") table.insert(QUEUE, { fn = fn, args = { ... }, delay = t }) end,
	wait = function(t) WAITS = (WAITS or 0) + 1 if DEADLINE and os.clock() > DEADLINE then print('STUCKWAIT', debug.traceback()) DEADLINE = os.clock() + 5 end if WAITS > 20000 then error('too many waits', 2) end if coroutine.isyieldable() and coroutine.running() ~= MAIN then table.insert(WAITERS, { co = coroutine.running(), t = t or 0 }) coroutine.yield() else SPINS = (SPINS or 0) + 1 if SPINS > 2000 then error('task.wait spinning without yielding', 2) end end return t or 0.03 end,
	cancel = function() end,
}
wait = task.wait
spawn = task.spawn
delay = task.delay
tick = os.clock
time = os.clock
