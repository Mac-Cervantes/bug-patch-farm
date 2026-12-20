-- Silly snacks from Chef Crumb's food cart. The character eats one and gets
-- a funny effect for 3 minutes. Looks only: no snack helps in the game, and
-- nothing a snack does touches another player. One effect at a time.

local Snacks = {}

Snacks.Seconds = 180

Snacks.List = {
	{ name = "Ice Cream", icon = "🍦", cost = 100, effect = "Giant head", color = Color3.fromRGB(255, 210, 225) },
	{ name = "Sour Lemon", icon = "🍋", cost = 150, effect = "Shrinks you", color = Color3.fromRGB(255, 235, 70) },
	{ name = "Hot Pepper", icon = "🌶️", cost = 150, effect = "Fire breath", color = Color3.fromRGB(230, 50, 40) },
	{ name = "Bubble Gum", icon = "🫧", cost = 200, effect = "Floaty jumps", color = Color3.fromRGB(255, 130, 200) },
	{ name = "Rainbow Cookie", icon = "🍪", cost = 250, effect = "Sparkle trail", color = Color3.fromRGB(150, 220, 255) },
}
Snacks.ByName = {}
for _, snack in Snacks.List do
	Snacks.ByName[snack.name] = snack
end

return Snacks
