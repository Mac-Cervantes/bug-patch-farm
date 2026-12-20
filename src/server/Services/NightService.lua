-- Night time. Every so often the sky goes dark for a few minutes, with a
-- server-wide alert. While it is night, ripening crops can turn Moonlit (a
-- night-only mutation) and attackers glow red in the dark.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local NightService = {}

local night = false
local N = GameConfig.Night

function NightService.isNight()
	return night
end

function NightService.start(deps)
	local announce = deps.announce
	task.spawn(function()
		task.wait(N.FirstDelay)
		while true do
			-- Remember the daytime look, so winter and summer both come back right.
			local day = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, OutdoorAmbient = Lighting.OutdoorAmbient, Ambient = Lighting.Ambient }
			night = true
			announce("NIGHT TIME! Moonlit crops can grow, and attackers glow in the dark.", Color3.fromRGB(150, 170, 255))
			TweenService:Create(Lighting, TweenInfo.new(6), {
				ClockTime = 24, -- sweeps through the evening to midnight
				Brightness = 0.6,
				OutdoorAmbient = Color3.fromRGB(70, 80, 120),
				Ambient = Color3.fromRGB(60, 65, 100),
			}):Play()
			task.wait(N.Seconds)
			night = false
			Lighting.ClockTime = 0
			TweenService:Create(Lighting, TweenInfo.new(6), day):Play()
			announce("The sun is up again.", Color3.fromRGB(255, 220, 120))
			task.wait(N.Every)
		end
	end)
end

return NightService
