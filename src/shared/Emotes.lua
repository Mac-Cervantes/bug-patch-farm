-- Dance emojis: dances the character performs and emoji bubbles that pop up
-- over the player's head. The dances are Roblox's own built-in emotes (every
-- avatar has them), played with Humanoid:PlayEmote, so no animation assets
-- are needed. Some emojis are earned by playing.

local Emotes = {}

-- `emote` is the built-in emote name.
Emotes.Dances = {
	{ icon = "💃", emote = "dance" },
	{ icon = "🕺", emote = "dance2" },
	{ icon = "🪩", emote = "dance3" },
	{ icon = "👋", emote = "wave" },
	{ icon = "🙌", emote = "cheer" },
	{ icon = "🤣", emote = "laugh" },
}

-- `need` is how it is unlocked: nil (free), "level10" or "boss".
Emotes.Emojis = {
	{ icon = "😂" },
	{ icon = "❤️" },
	{ icon = "👍" },
	{ icon = "🎉" },
	{ icon = "😮" },
	{ icon = "😭" },
	{ icon = "😎", need = "level10", how = "Level 10" },
	{ icon = "👑", need = "boss", how = "Beat a boss" },
}

return Emotes
