-- Every number worth tuning lives here.
local Config = {
	MaxPlayers = 4,

	-- Ten in-game days. 12 real minutes each is a two-hour campaign.
	Days = 10,
	DayLength = 12 * 60,
	-- Used instead of DayLength when testing inside Roblox Studio.
	StudioDayLength = 120,
	-- Where a Studio test begins: PARK, SURVIVE or BOSS. Ignored in the real game.
	StudioStart = "PARK",

	-- Once one player follows the masked man, the others have this long to join.
	GatherTimeout = 45,
	-- The story waits this long for someone who drops out to come back.
	RejoinTime = 60,

	WalkSpeed = 16,
	SprintSpeed = 24,
	CrouchSpeed = 8,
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

	-- Survival. The first three are measured in in-game days.
	HungerDays = 2.5,
	SleepDays = 3,
	HallucinateAfter = 2,
	SprintCost = 9,
	EnergyRegen = 7,
	RestTime = 12,
	BagSize = 8,

	-- Adrenaline Mode: once per in-game day.
	AdrenalineStress = 70,
	AdrenalineTime = 20,
	ExhaustTime = 15,

	-- Abilities
	MaxAbilities = 2,
	StrainWarn = 60,

	-- Going down, dying and turning
	DownTime = 45,
	ReviveHold = 4,
	BodyTime = 90,
	-- A turned player hunts their old team for this long before the
	-- creature takes over. Set PlayerControlledInfected to false to skip it.
	PlayerControlledInfected = true,
	InfectedTime = 45,

	PoisonDamage = 0.25,

	-- Cameras and capture
	AlarmTime = 30,
	CellTime = 45,

	-- Story
	Keys = 6,
	VoteDay = 2,
	EvidencePerDay = 9,
	EvidencePerDocument = 4,

	-- Boss
	BossHealth = { 900, 1500 },
	BossHealthPerPlayer = { 450, 700 },
	-- How long to outlast his second form, if you cannot beat it.
	SurviveBossTime = 150,

	-- Difficulty, chosen by vote in the park.
	Difficulty = {
		Story = { drain = 0.7, damage = 0.6, enemies = 0.7, loot = 1.3 },
		Normal = { drain = 1, damage = 1, enemies = 1, loot = 1 },
		Nightmare = { drain = 1.3, damage = 1.4, enemies = 1.4, loot = 0.75 },
	},

	-- Optional game passes. They only unlock flashlight colours, never power.
	-- Create the passes on Roblox, then put their IDs here. 0 means "not on sale".
	Passes = { Violet = 0, Gold = 0 },

	-- Sounds that ship with Roblox, reshaped by speed. Swap in your own IDs later.
	Sounds = {
		Good = { "volume_slider.ogg", 1.5, 0.5 },
		Bad = { "ouch.ogg", 0.5, 0.35 },
		Hurt = { "ouch.ogg", 0.8, 0.5 },
		Hit = { "action_jump_land.mp3", 0.7, 0.8 },
		Heart = { "action_jump_land.mp3", 0.45, 0.6 },
		Growl = { "oof.ogg", 0.28, 0.9 },
		Scream = { "ouch.ogg", 1.7, 1 },
		Alarm = { "volume_slider.ogg", 0.5, 0.6 },
		Slam = { "impact_explosion_03.mp3", 0.7, 0.9 },
		Door = { "impact_water.mp3", 0.4, 0.4 },
		Step = { "action_footsteps_plastic.mp3", 0.8, 0.5 },
		Transform = { "action_falling.ogg", 0.5, 0.9 },
		-- Loops
		Ambience = { "action_falling.ogg", 0.22, 0.16 },
		Chase = { "action_swim.mp3", 0.4, 0.5 },
		Boss = { "action_swim.mp3", 0.3, 0.8 },
	},
}

return Config
