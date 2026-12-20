-- Holiday events: short, dated events through the year (UTC dates). Each can
-- bring its own attackers, an egg hunt, and one garden skin that is only
-- sold while the event is on. The shop states the end date plainly; there
-- are no countdown timers on purchases. December's winter theme and the
-- Winter Pass are separate (WinterService, Season).

local Holidays = {}

-- `from` and `to` are { month, day }, both included. `theme` is a key in
-- Bugs.HolidayThemes; `skin` is a key in Cosmetics.Skins.
Holidays.List = {
	{ key = "Valentines", name = "Valentine's Event", from = { 2, 7 }, to = { 2, 14 }, ends = "February 14", theme = "Hearts", skin = "Sweetheart" },
	{ key = "EggHunt", name = "Egg Hunt", from = { 3, 22 }, to = { 4, 5 }, ends = "April 5", hunt = true, skin = "Pastel" },
	{ key = "Halloween", name = "Halloween Event", from = { 10, 24 }, to = { 10, 31 }, ends = "October 31", theme = "Ghosts", skin = "Haunted" },
}

Holidays.Hunt = { Eggs = 10, Respawn = 20, Coins = 250, FreeEggEvery = 10, FreeEgg = "Farm Egg" }

-- The event running at `now`, or nil.
function Holidays.current(now)
	local t = os.date("!*t", now)
	local today = t.month * 100 + t.day
	for _, holiday in Holidays.List do
		if today >= holiday.from[1] * 100 + holiday.from[2] and today <= holiday.to[1] * 100 + holiday.to[2] then
			return holiday
		end
	end
	return nil
end

return Holidays
