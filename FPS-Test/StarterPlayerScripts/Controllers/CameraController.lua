--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local MovementController = require(script.Parent.MovementController)

type WeaponStats = WeaponConfig.WeaponStats

local CameraController = {}

local localPlayer = Players.LocalPlayer

local BASE_FOV = 75
local ADS_FOV = 58
local KNIFE_FOV_BONUS = 3

local isADS = false
local canADS = false
local currentFOV = BASE_FOV

-- Recoil state (radians)
local targetRecoil = Vector2.zero -- X = yaw, Y = pitch
local appliedRecoil = Vector2.zero
local unrecoveredPitch = 0.0
local lastKickTime = 0.0

local connections: { RBXScriptConnection } = {}

function CameraController.IsADS(): boolean
	return isADS and canADS
end

function CameraController.SetCanADS(allowed: boolean)
	canADS = allowed
	if not allowed then
		isADS = false
	end
end

function CameraController.ApplyRecoilKick(stats: WeaponStats, shotIndex: number)
	local step = WeaponConfig.GetRecoilStep(stats, shotIndex)
	local pitchRad = math.rad(step.Y)
	local yawRad = math.rad(-step.X)

	targetRecoil += Vector2.new(yawRad, pitchRad)
	lastKickTime = os.clock()
end

function CameraController.ResetRecoil()
	targetRecoil = Vector2.zero
	appliedRecoil = Vector2.zero
	unrecoveredPitch = 0.0
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		if canADS then
			isADS = true
		end
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		isADS = false
	end
end

local function onRenderStep(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 then
		isADS = false
		CameraController.ResetRecoil()
		return
	end

	-- Smoothly apply queued recoil kick
	local kickAlpha = math.clamp(dt * 32, 0, 1)
	local nextApplied = appliedRecoil:Lerp(targetRecoil, kickAlpha)
	local deltaKick = nextApplied - appliedRecoil
	appliedRecoil = nextApplied

	if deltaKick.Magnitude > 0.00001 then
		camera.CFrame = camera.CFrame * CFrame.Angles(deltaKick.Y, deltaKick.X, 0)
		unrecoveredPitch += math.max(0, deltaKick.Y)
	end

	-- Track manual downward mouse compensation so recovery never snaps camera into the floor
	local mouseDelta = UserInputService:GetMouseDelta()
	if mouseDelta.Y > 0 and unrecoveredPitch > 0 then
		local estimatedPullDown = math.rad(mouseDelta.Y * 0.14)
		unrecoveredPitch = math.max(0, unrecoveredPitch - estimatedPullDown)
	end

	-- Recover uncompensated vertical recoil once burst/spray pauses
	if (os.clock() - lastKickTime) > 0.13 and unrecoveredPitch > 0 then
		local recoverRate = math.rad(14) * dt
		local recoverStep = math.min(unrecoveredPitch, recoverRate + unrecoveredPitch * math.clamp(dt * 8, 0, 1))
		unrecoveredPitch -= recoverStep
		camera.CFrame = camera.CFrame * CFrame.Angles(-recoverStep, 0, 0)
	end

	-- Subtle camera roll tilt when strafing + smooth ADS FOV transition
	local targetFOV = BASE_FOV
	if CameraController.IsADS() then
		targetFOV = ADS_FOV
	elseif MovementController.GetHorizontalSpeed() > 17 then
		targetFOV = BASE_FOV + KNIFE_FOV_BONUS
	end

	currentFOV += (targetFOV - currentFOV) * math.clamp(dt * 14, 0, 1)
	camera.FieldOfView = currentFOV
end

function CameraController.Init()
	localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	UserInputService.MouseIconEnabled = false

	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, localPlayer.CharacterAdded:Connect(function()
		isADS = false
		CameraController.ResetRecoil()
	end))

	RunService:BindToRenderStep("TacticalCamera", Enum.RenderPriority.Camera.Value + 1, onRenderStep)
end

return CameraController
