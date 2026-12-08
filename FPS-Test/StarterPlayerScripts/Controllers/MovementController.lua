--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local MovementController = {}

local localPlayer = Players.LocalPlayer
local currentCharacter: Model? = nil
local currentHumanoid: Humanoid? = nil
local currentRootPart: BasePart? = nil

local baseHipHeight = 2.0
local weaponSpeedMult = 1.0
local isWalking = false
local isCrouching = false
local crouchCameraOffset = 0.0
local horizontalSpeed = 0.0
local isGrounded = true

local connections: { RBXScriptConnection } = {}

function MovementController.SetWeaponSpeedMultiplier(mult: number)
	weaponSpeedMult = math.clamp(mult, 0.3, 1.5)
end

function MovementController.GetHorizontalSpeed(): number
	return horizontalSpeed
end

function MovementController.IsGrounded(): boolean
	return isGrounded
end

function MovementController.IsCrouching(): boolean
	return isCrouching
end

function MovementController.IsWalking(): boolean
	return isWalking
end

function MovementController.GetCrouchCameraOffset(): number
	return crouchCameraOffset
end

local function bindCharacter(character: Model)
	currentCharacter = character
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local rootPart = character:WaitForChild("HumanoidRootPart") :: BasePart

	currentHumanoid = humanoid
	currentRootPart = rootPart
	baseHipHeight = humanoid.HipHeight
	humanoid.JumpPower = GameConfig.JumpPower
	humanoid.UseJumpPower = true
	crouchCameraOffset = 0.0
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.LeftShift then
		isWalking = true
	elseif input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.C then
		isCrouching = true
	end
end

local function onInputEnded(input: InputObject)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		isWalking = false
	elseif input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.C then
		isCrouching = false
	end
end

local function onRenderStepped(dt: number)
	local humanoid = currentHumanoid
	local rootPart = currentRootPart
	if not humanoid or not rootPart or humanoid.Health <= 0 then
		horizontalSpeed = 0
		isGrounded = true
		return
	end

	local vel = rootPart.AssemblyLinearVelocity
	horizontalSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	isGrounded = humanoid.FloorMaterial ~= Enum.Material.Air

	local stanceMult = 1.0
	local targetHipHeight = baseHipHeight
	local targetCamOffset = 0.0

	if isCrouching then
		stanceMult = GameConfig.CrouchSpeedMultiplier
		targetHipHeight = math.max(0.25, baseHipHeight + GameConfig.CrouchHipHeightOffset)
		targetCamOffset = GameConfig.CrouchHipHeightOffset
	elseif isWalking then
		stanceMult = GameConfig.ShiftWalkMultiplier
	end

	local lerpAlpha = math.clamp(dt * 14, 0, 1)
	humanoid.HipHeight = humanoid.HipHeight + (targetHipHeight - humanoid.HipHeight) * lerpAlpha
	crouchCameraOffset = crouchCameraOffset + (targetCamOffset - crouchCameraOffset) * lerpAlpha
	humanoid.CameraOffset = Vector3.new(0, crouchCameraOffset, 0)
	humanoid.WalkSpeed = GameConfig.BaseWalkSpeed * weaponSpeedMult * stanceMult
end

function MovementController.Init()
	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))
	table.insert(connections, localPlayer.CharacterAdded:Connect(bindCharacter))

	if localPlayer.Character then
		bindCharacter(localPlayer.Character)
	end
end

return MovementController
