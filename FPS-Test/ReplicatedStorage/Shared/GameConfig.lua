--!strict
export type GameConfigType = {
	-- Match Rules
	RoundsToWin: number,
	MaxRounds: number,
	MinPlayersToStart: number,
	WaitingCheckInterval: number,
	BuyPhaseDuration: number,
	CombatPhaseDuration: number,
	RoundEndDuration: number,
	MatchEndDuration: number,

	-- Player Vitals & Armor
	BaseHealth: number,
	LightArmorMax: number,
	HeavyArmorMax: number,
	ArmorAbsorptionRatio: number,

	-- Tactical Movement
	BaseWalkSpeed: number,
	ShiftWalkMultiplier: number,
	CrouchSpeedMultiplier: number,
	CrouchHipHeightOffset: number,
	JumpPower: number,
	CounterStrafeSpeedThreshold: number,

	-- Economy (Credits)
	StartingCredits: number,
	MaxCredits: number,
	WinReward: number,
	LossRewardBase: number,
	LossStreakStep: number,
	MaxLossStreakBonus: number,
	KillReward: number,
	LightArmorCost: number,
	HeavyArmorCost: number,

	-- Teams
	TeamAttackers: string,
	TeamDefenders: string,
	AttackerTeamColor: BrickColor,
	DefenderTeamColor: BrickColor,
}

local GameConfig: GameConfigType = {
	-- Match Rules
	RoundsToWin = 7,
	MaxRounds = 13,
	MinPlayersToStart = 2,
	WaitingCheckInterval = 1,
	BuyPhaseDuration = 15,
	CombatPhaseDuration = 100,
	RoundEndDuration = 5,
	MatchEndDuration = 10,

	-- Player Vitals & Armor
	BaseHealth = 100,
	LightArmorMax = 25,
	HeavyArmorMax = 50,
	ArmorAbsorptionRatio = 0.65, -- 65% of incoming damage hits armor first

	-- Tactical Movement
	BaseWalkSpeed = 16,
	ShiftWalkMultiplier = 0.56, -- ~9 studs/s silent walk
	CrouchSpeedMultiplier = 0.45, -- ~7.2 studs/s crouch
	CrouchHipHeightOffset = -1.35,
	JumpPower = 42,
	CounterStrafeSpeedThreshold = 1.2, -- <= 1.2 studs/s counts as stationary accuracy

	-- Economy (Credits)
	StartingCredits = 800,
	MaxCredits = 9000,
	WinReward = 3000,
	LossRewardBase = 1900,
	LossStreakStep = 500,
	MaxLossStreakBonus = 1000,
	KillReward = 200,
	LightArmorCost = 400,
	HeavyArmorCost = 1000,

	-- Teams
	TeamAttackers = "Attackers",
	TeamDefenders = "Defenders",
	AttackerTeamColor = BrickColor.new("Bright red"),
	DefenderTeamColor = BrickColor.new("Bright bluish green"),
}

return GameConfig
