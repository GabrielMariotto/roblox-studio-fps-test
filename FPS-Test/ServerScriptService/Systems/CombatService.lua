--!strict
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)

type WeaponStats = WeaponConfig.WeaponStats
type KillCallback = (killer: Player, victim: Player?, isHeadshot: boolean) -> ()

export type AmmoEntry = {
	Mag: number,
	Reserve: number,
}

export type PlayerCombatState = {
	Loadout: { [number]: string },
	Ammo: { [number]: AmmoEntry },
	EquippedSlot: number,
	Armor: number,
	ActionId: number,
	EquipReadyTime: number,
	LastFireTime: number,
	IsReloading: boolean,
}

local CombatService = {}

CombatService.CombatEnabled = true
CombatService.AutoGrantTestPrimary = false

local playerStates: { [Player]: PlayerCombatState } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local killListeners: { KillCallback } = {}

local LEG_PARTS: { [string]: boolean } = {
	leftupperleg = true,
	leftlowerleg = true,
	leftfoot = true,
	rightupperleg = true,
	rightlowerleg = true,
	rightfoot = true,
	["left leg"] = true,
	["right leg"] = true,
}

local function getDroppedWeaponsFolder(): Folder
	local existing = workspace:FindFirstChild("DroppedWeapons")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "DroppedWeapons"
	folder.Parent = workspace
	return folder
end

function CombatService.ClearDroppedWeapons()
	local folder = workspace:FindFirstChild("DroppedWeapons")
	if folder then
		folder:ClearAllChildren()
	end
end

function CombatService.OnPlayerKilled(callback: KillCallback)
	table.insert(killListeners, callback)
end

local function createAmmoForWeapon(stats: WeaponStats): AmmoEntry
	return {
		Mag = stats.MagSize,
		Reserve = stats.ReserveAmmo,
	}
end

local function serializeLoadout(loadout: { [number]: string }): { [string]: string }
	local serialized: { [string]: string } = {}
	for slot = 1, 3 do
		local weaponId = loadout[slot]
		if weaponId then
			serialized[tostring(slot)] = weaponId
		end
	end
	return serialized
end

local function syncPlayerState(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end

	local activeSlot = state.EquippedSlot
	local activeWeaponId = state.Loadout[activeSlot]
	local activeAmmo = state.Ammo[activeSlot] or { Mag = 0, Reserve = 0 }
	local equipRemaining = math.max(0, state.EquipReadyTime - os.clock())

	Remotes.StateSync:FireClient(player, {
		Loadout = serializeLoadout(state.Loadout),
		EquippedSlot = activeSlot,
		WeaponId = activeWeaponId,
		Mag = activeAmmo.Mag,
		Reserve = activeAmmo.Reserve,
		Armor = state.Armor,
		IsReloading = state.IsReloading,
		EquipRemaining = equipRemaining,
	})
end

local function equipSlotInternal(player: Player, state: PlayerCombatState, slot: number)
	local weaponId = state.Loadout[slot]
	if not weaponId then
		return
	end
	local stats = WeaponConfig.Get(weaponId)
	if not stats then
		return
	end

	state.ActionId += 1
	state.IsReloading = false
	state.EquippedSlot = slot
	state.EquipReadyTime = os.clock() + stats.EquipTime
	syncPlayerState(player)
end

local function equipBestAvailableSlot(player: Player, state: PlayerCombatState)
	for _, candidateSlot in ipairs({ 1, 2, 3 }) do
		if state.Loadout[candidateSlot] then
			equipSlotInternal(player, state, candidateSlot)
			return
		end
	end
end

local function spawnWorldWeaponDrop(
	weaponId: string,
	ammoEntry: AmmoEntry,
	dropCFrame: CFrame,
	dropperUserId: number?
)
	local stats = WeaponConfig.Get(weaponId)
	if not stats or stats.Category == "Melee" then
		return
	end

	local folder = getDroppedWeaponsFolder()
	local dropModel = Instance.new("Model")
	dropModel.Name = "Dropped_" .. stats.Id

	local body = Instance.new("Part")
	body.Name = "WeaponBody"
	body.Size = if stats.Category == "Rifle" then Vector3.new(0.28, 0.34, 2.3) else Vector3.new(0.22, 0.28, 1.3)
	body.Color = if stats.Category == "Rifle" then Color3.fromRGB(48, 54, 64) else Color3.fromRGB(72, 78, 90)
	body.Material = Enum.Material.Metal
	body.CFrame = dropCFrame * CFrame.Angles(0, 0, math.rad(90))
	body.Anchored = false
	body.CanCollide = true
	body.CanQuery = false
	body.Parent = dropModel

	local trigger = Instance.new("Part")
	trigger.Name = "PickupTrigger"
	trigger.Size = Vector3.new(3.2, 2.4, 3.2)
	trigger.Transparency = 1
	trigger.CFrame = body.CFrame
	trigger.Anchored = false
	trigger.CanCollide = false
	trigger.CanQuery = false
	trigger.Massless = true
	trigger.Parent = dropModel

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = trigger
	weld.Parent = body

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(140, 28)
	billboard.StudsOffset = Vector3.new(0, 1.3, 0)
	billboard.MaxDistance = 24
	billboard.AlwaysOnTop = false
	billboard.Parent = body

	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromScale(1, 1)
	tag.BackgroundColor3 = Color3.fromRGB(16, 20, 26)
	tag.BackgroundTransparency = 0.3
	tag.BorderSizePixel = 0
	tag.Font = Enum.Font.GothamBold
	tag.TextSize = 11
	tag.TextColor3 = Color3.fromRGB(240, 244, 250)
	tag.Text = string.format("%s (%d/%d)", string.upper(stats.DisplayName), ammoEntry.Mag, ammoEntry.Reserve)
	tag.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = tag

	dropModel.PrimaryPart = body
	dropModel.Parent = folder

	-- Toss slightly forward
	body.AssemblyLinearVelocity = dropCFrame.LookVector * 12 + Vector3.new(0, 5, 0)

	local dropTime = os.clock()
	local claimed = false

	trigger.Touched:Connect(function(hitPart: BasePart)
		if claimed or not dropModel.Parent then
			return
		end

		local character = hitPart:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end

		local player = Players:GetPlayerFromCharacter(character)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not player or not humanoid or humanoid.Health <= 0 then
			return
		end

		-- Prevent dropper from instantly re-catching their own thrown weapon for 1.0s
		if dropperUserId and player.UserId == dropperUserId and (os.clock() - dropTime) < 1.0 then
			return
		end

		local state = playerStates[player]
		if not state then
			return
		end

		-- Auto-pickup only if that weapon slot is currently empty (Val / CS2 behavior)
		if state.Loadout[stats.Slot] ~= nil then
			return
		end

		claimed = true
		state.Loadout[stats.Slot] = stats.Id
		state.Ammo[stats.Slot] = {
			Mag = ammoEntry.Mag,
			Reserve = ammoEntry.Reserve,
		}

		-- Equip picked-up weapon if holding knife or empty slot
		if state.EquippedSlot == 3 or not state.Loadout[state.EquippedSlot] then
			equipSlotInternal(player, state, stats.Slot)
		else
			syncPlayerState(player)
		end

		dropModel:Destroy()
	end)

	Debris:AddItem(dropModel, 45)
end

function CombatService.DropSlotWeapon(player: Player, slot: number): boolean
	if slot ~= 1 and slot ~= 2 then
		return false
	end

	local state = playerStates[player]
	if not state then
		return false
	end

	local weaponId = state.Loadout[slot]
	if not weaponId then
		return false
	end

	local stats = WeaponConfig.Get(weaponId)
	if not stats or stats.Category == "Melee" then
		return false
	end

	local ammoEntry = state.Ammo[slot] or createAmmoForWeapon(stats)
	state.Loadout[slot] = nil
	state.Ammo[slot] = nil
	state.ActionId += 1
	state.IsReloading = false

	local character = player.Character
	local rootPart = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if rootPart then
		local dropCF = rootPart.CFrame * CFrame.new(0, 0.5, -2.6)
		spawnWorldWeaponDrop(weaponId, ammoEntry, dropCF, player.UserId)
	end

	if state.EquippedSlot == slot then
		equipBestAvailableSlot(player, state)
	else
		syncPlayerState(player)
	end

	return true
end

local function buildFreshState(keepSurviving: boolean, previous: PlayerCombatState?): PlayerCombatState
	local loadout: { [number]: string } = {}
	local ammo: { [number]: AmmoEntry } = {}

	if keepSurviving and previous then
		for slot, weaponId in pairs(previous.Loadout) do
			local stats = WeaponConfig.Get(weaponId)
			if stats then
				loadout[slot] = weaponId
				ammo[slot] = createAmmoForWeapon(stats)
			end
		end
	else
		for slot, defaultId in pairs(WeaponConfig.DefaultLoadout) do
			local stats = WeaponConfig.Get(defaultId)
			if stats then
				loadout[slot] = defaultId
				ammo[slot] = createAmmoForWeapon(stats)
			end
		end

		if CombatService.AutoGrantTestPrimary then
			local vandal = WeaponConfig.Get("Vandal")
			if vandal then
				loadout[1] = vandal.Id
				ammo[1] = createAmmoForWeapon(vandal)
			end
		end
	end

	local startSlot = if loadout[1] then 1 elseif loadout[2] then 2 else 3
	local startWeapon = if loadout[startSlot] then WeaponConfig.Get(loadout[startSlot]) else nil
	local equipDelay = if startWeapon then startWeapon.EquipTime else 0.35

	return {
		Loadout = loadout,
		Ammo = ammo,
		EquippedSlot = startSlot,
		Armor = if keepSurviving and previous then previous.Armor else 0,
		ActionId = if previous then previous.ActionId + 1 else 1,
		EquipReadyTime = os.clock() + equipDelay,
		LastFireTime = 0,
		IsReloading = false,
	}
end

function CombatService.SetCombatEnabled(enabled: boolean)
	CombatService.CombatEnabled = enabled
end

function CombatService.GetPlayerState(player: Player): PlayerCombatState?
	return playerStates[player]
end

function CombatService.ResetPlayerForRound(player: Player, keepSurvivingLoadout: boolean)
	local existing = playerStates[player]
	local newState = buildFreshState(keepSurvivingLoadout, existing)
	playerStates[player] = newState
	syncPlayerState(player)
end

function CombatService.GrantWeapon(player: Player, weaponId: string): boolean
	local state = playerStates[player]
	local stats = WeaponConfig.Get(weaponId)
	if not state or not stats then
		return false
	end

	-- If player already holds a different weapon in that slot, drop the old one onto the ground
	local existingId = state.Loadout[stats.Slot]
	if existingId and existingId ~= stats.Id then
		CombatService.DropSlotWeapon(player, stats.Slot)
	end

	state.Loadout[stats.Slot] = stats.Id
	state.Ammo[stats.Slot] = createAmmoForWeapon(stats)
	equipSlotInternal(player, state, stats.Slot)
	return true
end

function CombatService.SetArmor(player: Player, armorAmount: number)
	local state = playerStates[player]
	if not state then
		return
	end
	state.Armor = math.clamp(math.floor(armorAmount), 0, GameConfig.HeavyArmorMax)
	syncPlayerState(player)
end

local function raycastPierceAccessories(
	origin: Vector3,
	unitDir: Vector3,
	maxDistance: number,
	shooterCharacter: Model
): RaycastResult?
	local filterList: { Instance } = { shooterCharacter }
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

local function applyDamageToTarget(
	victimModel: Model,
	victimHumanoid: Humanoid,
	hitPartName: string,
	stats: WeaponStats
): (boolean, boolean, Player?)
	local normalizedName = string.lower(hitPartName)
	local isHeadshot = normalizedName == "head"
	local mult = 1.0
	if isHeadshot then
		mult = stats.HeadshotMultiplier
	elseif LEG_PARTS[normalizedName] then
		mult = stats.LegMultiplier
	end

	local rawDamage = stats.Damage * mult
	local finalHpDamage = rawDamage

	local victimPlayer = Players:GetPlayerFromCharacter(victimModel)
	if victimPlayer then
		local victimState = playerStates[victimPlayer]
		if victimState and victimState.Armor > 0 then
			local absorbed = math.min(victimState.Armor, rawDamage * GameConfig.ArmorAbsorptionRatio)
			victimState.Armor = math.max(0, victimState.Armor - absorbed)
			finalHpDamage = rawDamage - absorbed
			syncPlayerState(victimPlayer)
		end
	end

	local wasAlive = victimHumanoid.Health > 0
	victimHumanoid:TakeDamage(finalHpDamage)
	local isKill = wasAlive and victimHumanoid.Health <= 0

	if isKill and victimPlayer then
		-- Drop victim's best firearm on death
		local victimState = playerStates[victimPlayer]
		if victimState then
			if victimState.Loadout[1] then
				CombatService.DropSlotWeapon(victimPlayer, 1)
			elseif victimState.Loadout[2] then
				CombatService.DropSlotWeapon(victimPlayer, 2)
			end
		end
	end

	return isHeadshot, isKill, victimPlayer
end

local function handleFireWeapon(player: Player, origin: unknown, direction: unknown)
	if not CombatService.CombatEnabled then
		return
	end
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if origin ~= origin or direction ~= direction or direction.Magnitude < 0.001 then
		return
	end

	local state = playerStates[player]
	if not state or state.IsReloading then
		return
	end

	local now = os.clock()
	if now < state.EquipReadyTime then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local head = if character then character:FindFirstChild("Head") :: BasePart? else nil
	if not character or not humanoid or humanoid.Health <= 0 or not head then
		return
	end

	local weaponId = state.Loadout[state.EquippedSlot]
	local stats = if weaponId then WeaponConfig.Get(weaponId) else nil
	if not stats then
		return
	end

	local minInterval = (60 / stats.FireRate) * 0.88
	if (now - state.LastFireTime) < minInterval then
		return
	end

	if (origin - head.Position).Magnitude > 9 then
		return
	end

	local ammoEntry = state.Ammo[state.EquippedSlot]
	if stats.Category ~= "Melee" then
		if not ammoEntry or ammoEntry.Mag <= 0 then
			return
		end
		ammoEntry.Mag -= 1
	end

	state.LastFireTime = now
	syncPlayerState(player)

	local unitDir = direction.Unit
	local result = raycastPierceAccessories(origin, unitDir, stats.Range, character)
	local endPos = if result then result.Position else (origin + unitDir * stats.Range)
	local hitHeadshot = false

	if result and result.Instance then
		local hitPart = result.Instance
		local model = hitPart:FindFirstAncestorOfClass("Model")
		local targetHumanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil

		if model and targetHumanoid and targetHumanoid.Health > 0 then
			local victimPlayer = Players:GetPlayerFromCharacter(model)
			local isFriendly = victimPlayer ~= nil
				and player.Team ~= nil
				and victimPlayer.Team == player.Team

			if not isFriendly then
				local isHeadshot, isKill, hitPlayer = applyDamageToTarget(
					model,
					targetHumanoid,
					hitPart.Name,
					stats
				)
				hitHeadshot = isHeadshot

				Remotes.HitConfirmed:FireClient(player, isHeadshot, isKill, model.Name)
				if isKill then
					Remotes.KillFeed:FireAllClients(player.Name, model.Name, stats.Id, isHeadshot)
					for _, listener in ipairs(killListeners) do
						listener(player, hitPlayer, isHeadshot)
					end
				end
			end
		end
	end

	Remotes.ReplicateShot:FireAllClients(player, origin, endPos, hitHeadshot)
end

local function handleSwitchSlot(player: Player, slot: unknown)
	if typeof(slot) ~= "number" then
		return
	end
	local intSlot = math.floor(slot)
	if intSlot < 1 or intSlot > 3 then
		return
	end

	local state = playerStates[player]
	if not state or state.EquippedSlot == intSlot then
		return
	end
	if not state.Loadout[intSlot] then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	equipSlotInternal(player, state, intSlot)
end

local function handleReloadWeapon(player: Player)
	local state = playerStates[player]
	if not state or state.IsReloading then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local slot = state.EquippedSlot
	local weaponId = state.Loadout[slot]
	local stats = if weaponId then WeaponConfig.Get(weaponId) else nil
	local ammoEntry = state.Ammo[slot]

	if not stats or not ammoEntry or stats.Category == "Melee" then
		return
	end
	if ammoEntry.Mag >= stats.MagSize or ammoEntry.Reserve <= 0 then
		return
	end

	state.ActionId += 1
	local capturedActionId = state.ActionId
	state.IsReloading = true
	syncPlayerState(player)

	task.delay(stats.ReloadTime, function()
		local currentState = playerStates[player]
		if not currentState or currentState.ActionId ~= capturedActionId then
			return
		end

		local liveChar = player.Character
		local liveHum = if liveChar then liveChar:FindFirstChildOfClass("Humanoid") else nil
		if not liveHum or liveHum.Health <= 0 then
			currentState.IsReloading = false
			return
		end

		local currentAmmo = currentState.Ammo[slot]
		if currentAmmo then
			local needed = stats.MagSize - currentAmmo.Mag
			local toLoad = math.min(needed, currentAmmo.Reserve)
			currentAmmo.Mag += toLoad
			currentAmmo.Reserve -= toLoad
		end

		currentState.IsReloading = false
		syncPlayerState(player)
	end)
end

local function handleDropWeapon(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	CombatService.DropSlotWeapon(player, state.EquippedSlot)
end

local function onPlayerAdded(player: Player)
	playerConnections[player] = {}
	playerStates[player] = buildFreshState(false, nil)

	local charConn = player.CharacterAdded:Connect(function()
		if not playerStates[player] then
			playerStates[player] = buildFreshState(false, nil)
		end
		task.defer(function()
			syncPlayerState(player)
		end)
	end)

	table.insert(playerConnections[player], charConn)
end

local function onPlayerRemoving(player: Player)
	local conns = playerConnections[player]
	if conns then
		for _, conn in ipairs(conns) do
			conn:Disconnect()
		end
		playerConnections[player] = nil
	end
	playerStates[player] = nil
end

function CombatService.Init()
	getDroppedWeaponsFolder()

	Remotes.FireWeapon.OnServerEvent:Connect(handleFireWeapon)
	Remotes.SwitchSlot.OnServerEvent:Connect(handleSwitchSlot)
	Remotes.ReloadWeapon.OnServerEvent:Connect(handleReloadWeapon)
	Remotes.DropWeapon.OnServerEvent:Connect(handleDropWeapon)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, existingPlayer in ipairs(Players:GetPlayers()) do
		onPlayerAdded(existingPlayer)
	end
end

return CombatService
