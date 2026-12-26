-- Every number worth tuning lives here.
local Config = {
	MaxPlayers = 4,

	-- Ten in-game days. 12 real minutes each is a two-hour campaign.
	Days = 10,
	DayLength = 12 * 60,
	-- Used instead of DayLength when testing inside Roblox Studio.
	StudioDayLength = 60,

	-- Once one player follows the masked man, the others have this long to join.
	GatherTimeout = 45,

	-- The story waits this long for someone who drops out to come back.
	RejoinTime = 60,

	WalkSpeed = 16,
	JumpHeight = 7.2,

	FallDamage = 10,
	SteamDamage = 15,
	HurtCooldown = 1,
	-- Nobody can cross a parkour section faster than this. Stops teleport cheats.
	MinCourseTime = 2.4,

	TileDelay = 0.7,
	TileReturn = 4,

	CrankGain = 9,
	CrankDecay = 6,
	LeverHoldTime = 14,

	PromptRange = 17,
	MaxAnswerLength = 16,

	-- Built-in Studio sounds. Replace with your own uploaded audio IDs later.
	Sounds = {
		Good = "rbxasset://sounds/electronicpingshort.wav",
		Bad = "rbxasset://sounds/snap.mp3",
	},
}

return Config
