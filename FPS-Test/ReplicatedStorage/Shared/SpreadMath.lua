--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)

type WeaponStats = WeaponConfig.WeaponStats

local SpreadMath = {}

local defaultRng = Random.new()

function SpreadMath.CalculateSpreadDegrees(
	stats: WeaponStats,
	horizontalSpeed: number,
	isGrounded: boolean,
	isCrouching: boolean,
	recoilShotIndex: number
): number
	if stats.Category == "Melee" then
		return 0
	end

	local spread = stats.BaseSpread
	if isCrouching and isGrounded then
		spread *= stats.CrouchSpreadMult
	end

	-- Movement inaccuracy with counter-strafe deadzone
	local deadzone = GameConfig.CounterStrafeSpeedThreshold
	local walkSpeed = GameConfig.BaseWalkSpeed * GameConfig.ShiftWalkMultiplier
	local runSpeed = GameConfig.BaseWalkSpeed * stats.MoveSpeedMult

	if horizontalSpeed > deadzone then
		if horizontalSpeed <= walkSpeed then
			local alpha = math.clamp((horizontalSpeed - deadzone) / math.max(walkSpeed - deadzone, 0.01), 0, 1)
			spread += stats.WalkSpreadAdd * alpha
		else
			local alpha = math.clamp((horizontalSpeed - walkSpeed) / math.max(runSpeed - walkSpeed, 0.01), 0, 1)
			spread += stats.WalkSpreadAdd + (stats.MoveSpreadAdd - stats.WalkSpreadAdd) * alpha
		end
	end

	-- Airborne inaccuracy penalty
	if not isGrounded then
		spread += stats.JumpSpreadAdd
	end

	-- Consecutive shot spray bloom
	if recoilShotIndex > 1 then
		local bloomShots = math.min(recoilShotIndex - 1, 12)
		spread += bloomShots * (stats.BaseSpread * 0.7)
	end

	return spread
end

function SpreadMath.ApplySpreadToDirection(direction: Vector3, spreadDegrees: number, rng: Random?): Vector3
	local unitDir = direction.Unit
	if spreadDegrees <= 0.0001 then
		return unitDir
	end

	local generator = rng or defaultRng
	local maxAngleRad = math.rad(spreadDegrees)

	-- Uniform angular distribution inside cone
	local theta = generator:NextNumber(0, math.pi * 2)
	local radius = math.sqrt(generator:NextNumber(0, 1)) * maxAngleRad

	local worldUp = if math.abs(unitDir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local right = unitDir:Cross(worldUp).Unit
	local up = right:Cross(unitDir).Unit

	local offset = (right * math.cos(theta) + up * math.sin(theta)) * math.tan(radius)
	return (unitDir + offset).Unit
end

function SpreadMath.SpreadToCrosshairPixels(spreadDegrees: number, fovDegrees: number, viewportHeight: number): number
	local halfFovRad = math.rad(math.max(fovDegrees, 1) * 0.5)
	local spreadRad = math.rad(math.max(spreadDegrees, 0))
	local pixels = (math.tan(spreadRad) / math.tan(halfFovRad)) * (viewportHeight * 0.5)
	return math.clamp(pixels + 4, 4, 180)
end

return SpreadMath
