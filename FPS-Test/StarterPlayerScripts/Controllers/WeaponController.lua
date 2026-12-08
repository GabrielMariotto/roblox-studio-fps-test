--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local SpreadMath = require(ReplicatedStorage.Shared.SpreadMath)
local MovementController = require(script.Parent.MovementController)
local CameraController = require(script.Parent.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)

type WeaponStats = WeaponConfig.WeaponStats
type ShotCallback = (stats: WeaponStats, recoilIndex: number, spreadDeg: number) -> ()

local WeaponController = {}

local localPlayer = Players.LocalPlayer
local rng = Random.new()

-- Local synced state from server
local loadout: { [number]: string } = {}
local equippedSlot = 2
local previousSlot = 3
local activeWeaponId: string? = nil
local currentMag = 0
local currentReserve = 0
local isReloading = false
local equipReadyTime = 0
local combatAllowed = true

-- Firing and recoil state
local isTriggerHeld = false
local triggerJustPressed = false
local lastShotTime = 0
local recoilShotIndex = 0
local currentSpreadDegrees = 0

local shotListeners: { ShotCallback } = {}
local connections: { RBXScriptConnection } = {}

local SLOT_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
}

function WeaponController.OnShotFired(callback: ShotCallback)
	table.insert(shotListeners, callback)
end

function WeaponController.GetEquippedStats(): WeaponStats?
	if not activeWeaponId then
		return nil
	end
	return WeaponConfig.Get(activeWeaponId)
end

function WeaponController.GetCurrentSpreadDegrees(): number
	return currentSpreadDegrees
end

function WeaponController.GetAmmoState(): (number, number, boolean)
	return currentMag, currentReserve, isReloading
end

function WeaponController.GetRecoilIndex(): number
	return recoilShotIndex
end

local function spawnTracerVisual(origin: Vector3, endPos: Vector3, isHeadshot: boolean)
	local distance = (endPos - origin).Magnitude
	if distance < 0.5 then
		return
	end

	local tracer = Instance.new("Part")
	tracer.Name = "BulletTracer"
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = if isHeadshot then Color3.fromRGB(255, 75, 75) else Color3.fromRGB(255, 230, 140)
	tracer.Transparency = 0.25
	tracer.Size = Vector3.new(0.05, 0.05, math.min(distance, 28))
	tracer.CFrame = CFrame.lookAt(origin:Lerp(endPos, 0.5), endPos)
	tracer.Parent = workspace
	Debris:AddItem(tracer, 0.065)

	local impact = Instance.new("Part")
	impact.Name = "BulletImpact"
	impact.Anchored = true
	impact.CanCollide = false
	impact.CanQuery = false
	impact.CanTouch = false
	impact.Material = Enum.Material.Neon
	impact.Color = if isHeadshot then Color3.fromRGB(255, 60, 60) else Color3.fromRGB(255, 190, 90)
	impact.Size = Vector3.new(0.16, 0.16, 0.16)
	impact.CFrame = CFrame.new(endPos)
	impact.Parent = workspace
	Debris:AddItem(impact, 0.22)
end

local function raycastPreviewPierceAccessories(
	origin: Vector3,
	unitDir: Vector3,
	maxDistance: number,
	localCharacter: Model
): RaycastResult?
	local filterList: { Instance } = { localCharacter }
	local droppedFolder = workspace:FindFirstChild("DroppedWeapons")
	if droppedFolder then
		table.insert(filterList, droppedFolder)
	end

	local currentOrigin = origin
	local remainingDist = maxDistance

	for _ = 1, 6 do
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = filterList
		rayParams.IgnoreWater = true

		local result = workspace:Raycast(currentOrigin, unitDir * remainingDist, rayParams)
		if not result or not result.Instance then
			return nil
		end

		local accessory = result.Instance:FindFirstAncestorOfClass("Accessory")
		if accessory then
			table.insert(filterList, accessory)
			local traveled = (result.Position - currentOrigin).Magnitude + 0.01
			remainingDist -= traveled
			if remainingDist <= 0.1 then
				return nil
			end
			currentOrigin = result.Position + unitDir * 0.01
			continue
		end

		return result
	end

	return nil
end

local function isPlayerAlive(): boolean
	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return character ~= nil and humanoid ~= nil and humanoid.Health > 0
end

local function computeEffectiveSpread(stats: WeaponStats): number
	local speed = MovementController.GetHorizontalSpeed()
	local grounded = MovementController.IsGrounded()
	local crouching = MovementController.IsCrouching()
	local spread = SpreadMath.CalculateSpreadDegrees(stats, speed, grounded, crouching, recoilShotIndex)

	if CameraController.IsADS() and stats.Category == "Rifle" then
		spread *= 0.8
	end
	return spread
end

local function requestSwitchSlot(targetSlot: number)
	if targetSlot == equippedSlot or not loadout[targetSlot] then
		return
	end
	if not isPlayerAlive() then
		return
	end
	previousSlot = equippedSlot
	recoilShotIndex = 0
	CameraController.ResetRecoil()
	Remotes.SwitchSlot:FireServer(targetSlot)
end

local function requestReload()
	local stats = WeaponController.GetEquippedStats()
	if not stats or stats.Category == "Melee" or isReloading then
		return
	end
	if currentMag >= stats.MagSize or currentReserve <= 0 then
		return
	end
	if not isPlayerAlive() then
		return
	end
	Remotes.ReloadWeapon:FireServer()
end

local function requestDropWeapon()
	local stats = WeaponController.GetEquippedStats()
	if not stats or stats.Category == "Melee" or not isPlayerAlive() then
		return
	end
	recoilShotIndex = 0
	CameraController.ResetRecoil()
	Remotes.DropWeapon:FireServer()
end

local function tryFireShot()
	local stats = WeaponController.GetEquippedStats()
	if not stats or not isPlayerAlive() or not combatAllowed then
		return
	end
	if isReloading or os.clock() < equipReadyTime then
		return
	end

	local now = os.clock()
	local shotInterval = 60 / stats.FireRate
	if (now - lastShotTime) < shotInterval then
		return
	end

	if stats.Category ~= "Melee" and currentMag <= 0 then
		triggerJustPressed = false
		requestReload()
		return
	end

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	if (now - lastShotTime) > stats.RecoilResetTime then
		recoilShotIndex = 1
	else
		recoilShotIndex += 1
	end

	lastShotTime = now
	triggerJustPressed = false

	if stats.Category ~= "Melee" then
		currentMag = math.max(0, currentMag - 1)
	end

	local spreadDeg = computeEffectiveSpread(stats)
	currentSpreadDegrees = spreadDeg

	local camCF = camera.CFrame
	local shotDir = SpreadMath.ApplySpreadToDirection(camCF.LookVector, spreadDeg, rng)

	Remotes.FireWeapon:FireServer(camCF.Position, shotDir)

	CameraController.ApplyRecoilKick(stats, recoilShotIndex)
	ViewmodelController.PlayShotKick(stats)

	local character = localPlayer.Character
	if character and stats.Category ~= "Melee" then
		local preview = raycastPreviewPierceAccessories(camCF.Position, shotDir, stats.Range, character)
		local endPos = if preview then preview.Position else (camCF.Position + shotDir * stats.Range)
		local isHead = preview ~= nil
			and preview.Instance ~= nil
			and string.lower(preview.Instance.Name) == "head"
		local muzzleOrigin = ViewmodelController.GetMuzzleWorldPosition()
			or (camCF.Position + camCF.RightVector * 0.25 - camCF.UpVector * 0.2)
		spawnTracerVisual(muzzleOrigin, endPos, isHead)
	end

	for _, listener in ipairs(shotListeners) do
		listener(stats, recoilShotIndex, spreadDeg)
	end
end

local function onStateSync(payload: any)
	if typeof(payload) ~= "table" then
		return
	end

	if typeof(payload.Loadout) == "table" then
		local parsed: { [number]: string } = {}
		for slot = 1, 3 do
			local weaponId = payload.Loadout[tostring(slot)] or payload.Loadout[slot]
			if typeof(weaponId) == "string" then
				parsed[slot] = weaponId
			end
		end
		loadout = parsed
	end
	if typeof(payload.EquippedSlot) == "number" then
		if payload.EquippedSlot ~= equippedSlot then
			previousSlot = equippedSlot
			equippedSlot = payload.EquippedSlot
		end
	end
	if typeof(payload.WeaponId) == "string" then
		activeWeaponId = payload.WeaponId
		ViewmodelController.SetWeapon(payload.WeaponId)
		local stats = WeaponConfig.Get(payload.WeaponId)
		if stats then
			MovementController.SetWeaponSpeedMultiplier(stats.MoveSpeedMult)
			CameraController.SetCanADS(stats.Category == "Rifle")
		end
	end
	if typeof(payload.Mag) == "number" then
		currentMag = payload.Mag
	end
	if typeof(payload.Reserve) == "number" then
		currentReserve = payload.Reserve
	end
	if typeof(payload.IsReloading) == "boolean" then
		isReloading = payload.IsReloading
		ViewmodelController.SetReloading(payload.IsReloading)
	end
	if typeof(payload.EquipRemaining) == "number" then
		equipReadyTime = os.clock() + payload.EquipRemaining
	end
end

local function onRoundStateChanged(phase: string)
	combatAllowed = (phase == "Waiting" or phase == "Combat")
	if not combatAllowed then
		isTriggerHeld = false
		triggerJustPressed = false
	end
end

local function onReplicateShot(shooter: Player, origin: Vector3, endPos: Vector3, isHeadshot: boolean)
	if shooter == localPlayer then
		return
	end
	spawnTracerVisual(origin, endPos, isHeadshot)
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if combatAllowed then
			isTriggerHeld = true
			triggerJustPressed = true
		end
		return
	end

	local mappedSlot = SLOT_KEYS[input.KeyCode]
	if mappedSlot then
		requestSwitchSlot(mappedSlot)
		return
	end

	if input.KeyCode == Enum.KeyCode.Q then
		requestSwitchSlot(previousSlot)
	elseif input.KeyCode == Enum.KeyCode.R then
		requestReload()
	elseif input.KeyCode == Enum.KeyCode.G then
		requestDropWeapon()
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isTriggerHeld = false
		triggerJustPressed = false
	end
end

local function onRenderStepped()
	local stats = WeaponController.GetEquippedStats()
	if not stats then
		currentSpreadDegrees = 0
		return
	end

	if activeWeaponId and isPlayerAlive() then
		ViewmodelController.SetWeapon(activeWeaponId)
	end

	if (os.clock() - lastShotTime) > stats.RecoilResetTime then
		recoilShotIndex = 0
	end

	currentSpreadDegrees = computeEffectiveSpread(stats)

	if stats.Automatic then
		if isTriggerHeld then
			tryFireShot()
		end
	else
		if triggerJustPressed then
			tryFireShot()
		end
	end
end

function WeaponController.Init()
	table.insert(connections, Remotes.StateSync.OnClientEvent:Connect(onStateSync))
	table.insert(connections, Remotes.RoundStateChanged.OnClientEvent:Connect(onRoundStateChanged))
	table.insert(connections, Remotes.ReplicateShot.OnClientEvent:Connect(onReplicateShot))
	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, RunService.RenderStepped:Connect(onRenderStepped))
end

return WeaponController
