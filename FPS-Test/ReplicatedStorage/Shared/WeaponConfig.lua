--!strict
export type WeaponCategory = "Rifle" | "Pistol" | "Melee"

export type WeaponStats = {
	Id: string,
	DisplayName: string,
	Slot: number, -- 1 = Primary, 2 = Secondary, 3 = Melee
	Category: WeaponCategory,
	Cost: number,
	Automatic: boolean,
	FireRate: number, -- rounds per minute
	Damage: number,
	HeadshotMultiplier: number,
	LegMultiplier: number,
	Range: number,
	MagSize: number,
	ReserveAmmo: number,
	ReloadTime: number,
	EquipTime: number,
	MoveSpeedMult: number,
	BaseSpread: number, -- stationary first-shot half-angle in degrees
	WalkSpreadAdd: number, -- added degrees when shift-walking
	MoveSpreadAdd: number, -- added degrees at full run speed
	JumpSpreadAdd: number, -- added degrees while airborne
	CrouchSpreadMult: number, -- multiplier on BaseSpread when crouched
	RecoilResetTime: number, -- seconds without firing before spray resets
	RecoilPattern: { Vector2 }, -- X = yaw deg, Y = pitch deg per shot
}

local WeaponConfig = {}

WeaponConfig.DefaultLoadout = {
	[2] = "Ghost",
	[3] = "TacticalKnife",
} :: { [number]: string }

WeaponConfig.Weapons = {
	Vandal = {
		Id = "Vandal",
		DisplayName = "Vandal",
		Slot = 1,
		Category = "Rifle",
		Cost = 2900,
		Automatic = true,
		FireRate = 585,
		Damage = 40,
		HeadshotMultiplier = 4.0, -- 160 dmg 1-tap at any range
		LegMultiplier = 0.85,
		Range = 500,
		MagSize = 25,
		ReserveAmmo = 75,
		ReloadTime = 2.25,
		EquipTime = 0.75,
		MoveSpeedMult = 0.88,
		BaseSpread = 0.14,
		WalkSpreadAdd = 1.15,
		MoveSpreadAdd = 4.8,
		JumpSpreadAdd = 8.0,
		CrouchSpreadMult = 0.75,
		RecoilResetTime = 0.38,
		RecoilPattern = {
			Vector2.new(0.0, 1.35),
			Vector2.new(0.1, 1.65),
			Vector2.new(-0.15, 1.95),
			Vector2.new(0.25, 2.15),
			Vector2.new(-0.45, 1.85),
			Vector2.new(-0.85, 1.30),
			Vector2.new(-1.10, 0.85),
			Vector2.new(-0.60, 0.55),
			Vector2.new(0.75, 0.45),
			Vector2.new(1.25, 0.40),
			Vector2.new(1.35, 0.35),
			Vector2.new(0.40, 0.30),
			Vector2.new(-0.95, 0.30),
			Vector2.new(-1.30, 0.25),
			Vector2.new(0.85, 0.25),
		},
	},

	Phantom = {
		Id = "Phantom",
		DisplayName = "Phantom",
		Slot = 1,
		Category = "Rifle",
		Cost = 2900,
		Automatic = true,
		FireRate = 660,
		Damage = 35,
		HeadshotMultiplier = 4.0, -- 140 dmg close headshot
		LegMultiplier = 0.85,
		Range = 450,
		MagSize = 30,
		ReserveAmmo = 90,
		ReloadTime = 2.10,
		EquipTime = 0.70,
		MoveSpeedMult = 0.90,
		BaseSpread = 0.11,
		WalkSpreadAdd = 1.00,
		MoveSpreadAdd = 4.2,
		JumpSpreadAdd = 7.4,
		CrouchSpreadMult = 0.72,
		RecoilResetTime = 0.34,
		RecoilPattern = {
			Vector2.new(0.0, 1.10),
			Vector2.new(0.08, 1.35),
			Vector2.new(-0.10, 1.55),
			Vector2.new(0.18, 1.70),
			Vector2.new(-0.30, 1.45),
			Vector2.new(-0.65, 1.05),
			Vector2.new(-0.85, 0.65),
			Vector2.new(-0.40, 0.45),
			Vector2.new(0.55, 0.35),
			Vector2.new(0.95, 0.30),
			Vector2.new(1.00, 0.25),
			Vector2.new(0.25, 0.25),
			Vector2.new(-0.70, 0.20),
			Vector2.new(-0.90, 0.20),
			Vector2.new(0.60, 0.20),
		},
	},

	Ghost = {
		Id = "Ghost",
		DisplayName = "Ghost",
		Slot = 2,
		Category = "Pistol",
		Cost = 500,
		Automatic = false,
		FireRate = 405,
		Damage = 30,
		HeadshotMultiplier = 3.5, -- 105 dmg 1-tap vs unarmored
		LegMultiplier = 0.85,
		Range = 320,
		MagSize = 15,
		ReserveAmmo = 45,
		ReloadTime = 1.50,
		EquipTime = 0.45,
		MoveSpeedMult = 0.96,
		BaseSpread = 0.18,
		WalkSpreadAdd = 0.65,
		MoveSpreadAdd = 2.4,
		JumpSpreadAdd = 5.5,
		CrouchSpreadMult = 0.75,
		RecoilResetTime = 0.28,
		RecoilPattern = {
			Vector2.new(0.0, 1.45),
			Vector2.new(0.12, 1.60),
			Vector2.new(-0.14, 1.70),
			Vector2.new(0.20, 1.75),
			Vector2.new(-0.22, 1.65),
		},
	},

	Sheriff = {
		Id = "Sheriff",
		DisplayName = "Sheriff",
		Slot = 2,
		Category = "Pistol",
		Cost = 800,
		Automatic = false,
		FireRate = 240,
		Damage = 55,
		HeadshotMultiplier = 2.9, -- 159 dmg 1-tap through heavy armor
		LegMultiplier = 0.85,
		Range = 350,
		MagSize = 6,
		ReserveAmmo = 24,
		ReloadTime = 2.25,
		EquipTime = 0.65,
		MoveSpeedMult = 0.92,
		BaseSpread = 0.16,
		WalkSpreadAdd = 0.95,
		MoveSpreadAdd = 3.6,
		JumpSpreadAdd = 7.0,
		CrouchSpreadMult = 0.75,
		RecoilResetTime = 0.45,
		RecoilPattern = {
			Vector2.new(0.0, 3.40),
			Vector2.new(0.25, 3.80),
			Vector2.new(-0.35, 4.00),
		},
	},

	TacticalKnife = {
		Id = "TacticalKnife",
		DisplayName = "Tactical Knife",
		Slot = 3,
		Category = "Melee",
		Cost = 0,
		Automatic = false,
		FireRate = 120,
		Damage = 50,
		HeadshotMultiplier = 1.5,
		LegMultiplier = 1.0,
		Range = 7,
		MagSize = 1,
		ReserveAmmo = 0,
		ReloadTime = 0,
		EquipTime = 0.35,
		MoveSpeedMult = 1.15, -- Fastest movement speed when holding knife
		BaseSpread = 0,
		WalkSpreadAdd = 0,
		MoveSpreadAdd = 0,
		JumpSpreadAdd = 0,
		CrouchSpreadMult = 1,
		RecoilResetTime = 0.2,
		RecoilPattern = {},
	},
} :: { [string]: WeaponStats }

function WeaponConfig.Get(weaponId: string): WeaponStats?
	return WeaponConfig.Weapons[weaponId]
end

function WeaponConfig.GetRecoilStep(stats: WeaponStats, shotIndex: number): Vector2
	local pattern = stats.RecoilPattern
	local count = #pattern
	if count == 0 then
		return Vector2.zero
	end
	if shotIndex <= count then
		return pattern[shotIndex]
	end
	-- Oscillate horizontal spray on sustained mag dumps
	local tail = pattern[count]
	local sway = math.sin(shotIndex * 1.4) * 1.15
	return Vector2.new(sway, tail.Y)
end

function WeaponConfig.GetBuyableWeapons(): { WeaponStats }
	local list: { WeaponStats } = {}
	for _, stats in pairs(WeaponConfig.Weapons) do
		if stats.Cost > 0 then
			table.insert(list, stats)
		end
	end
	table.sort(list, function(a, b)
		if a.Slot ~= b.Slot then
			return a.Slot < b.Slot
		end
		return a.Cost < b.Cost
	end)
	return list
end

return WeaponConfig
