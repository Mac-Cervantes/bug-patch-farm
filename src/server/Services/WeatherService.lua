-- Weather events: every 15 minutes a weather rolls for a few minutes and
-- boosts a mutation. Everyone on the server sees it, which gives a reason
-- to stay on and to check back.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Daily = require(ReplicatedStorage.Shared.Daily)

local WeatherService = {}

local current = nil
local endsAt = 0
local nextAt = 0
local announce, onWeatherChanged

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "WeatherTint"
tint.Parent = Lighting

local function pick(rng)
	local roll = rng:NextNumber() * 100
	local acc = 0
	for _, w in Daily.Weathers do
		acc += w.chance
		if roll < acc then
			return w
		end
	end
	return Daily.Weathers[1]
end

function WeatherService.current()
	if current and os.time() < endsAt then
		return current
	end
	return nil
end

function WeatherService.view()
	local w = WeatherService.current()
	return {
		name = w and w.name or nil,
		text = w and w.text or nil,
		endsAt = w and endsAt or nil,
		nextAt = nextAt,
	}
end

function WeatherService.mutationBoost()
	local w = WeatherService.current()
	return w and w.mutationBoost or nil
end

function WeatherService.start(deps, changed)
	announce = deps.announce
	onWeatherChanged = changed
	local rng = Random.new()
	nextAt = os.time() + 120 -- first one soon after the server starts
	task.spawn(function()
		while true do
			task.wait(math.max(1, nextAt - os.time()))
			current = pick(rng)
			endsAt = os.time() + Daily.WeatherLength
			nextAt = os.time() + Daily.WeatherEvery
			tint.TintColor = Color3.new(1, 1, 1):Lerp(current.color, 0.25)
			announce(current.text, current.color)
			onWeatherChanged()
			task.wait(Daily.WeatherLength)
			current = nil
			tint.TintColor = Color3.new(1, 1, 1)
			announce("The weather cleared.", Color3.fromRGB(220, 220, 220))
			onWeatherChanged()
		end
	end)
end

return WeatherService
