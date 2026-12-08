--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local MovementController = require(script.Parent.MovementController)
local CameraController = require(script.Parent.CameraController)

type WeaponStats = WeaponConfig.WeaponStats

local ViewmodelController = {}

local localPlayer = Players.LocalPlayer

local viewmodel: Model? = nil
local rootPart: BasePart? = nil
local muzzlePart: BasePart? = nil
local muzzleFlashLight: PointLight? = nil
local currentBuiltWeaponId: string? = nil

-- Animation states
local swayOffset = Vector2.zero
local bobTimer = 0.0
local adsAlpha = 0.0
local kickBack = 0.0
local kickPitch = 0.0
local equipAlpha = 0.0
local reloadAlpha = 0.0
local flashTimer = 0.0
local isReloadingState = false

local connections: { RBXScriptConnection } = {}

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: EnumItem,
	offsetCFrame: CFrame
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material :: Enum.Material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part:SetAttribute("LocalOffset", offsetCFrame)
	part.Parent = parent
	return part
end

local function destroyViewmodel()
	if viewmodel then
		viewmodel:Destroy()
		viewmodel = nil
	end
	rootPart = nil
	muzzlePart = nil
	muzzleFlashLight = nil
	currentBuiltWeaponId = nil
end

local function buildWeaponParts(model: Model, weaponId: string)
	local sleeveColor = Color3.fromRGB(32, 36, 44)
	local gloveColor = Color3.fromRGB(22, 24, 28)
	local gunDark = Color3.fromRGB(34, 37, 42)
	local gunAccent = Color3.fromRGB(70, 76, 86)

	if weaponId == "TacticalKnife" then
		-- Right hand + tactical karambit/bayonet blade
		createPart(model, "RightArm", Vector3.new(0.24, 0.24, 1.05), sleeveColor, Enum.Material.SmoothPlastic, CFrame.new(0.42, -0.36, -0.45) * CFrame.Angles(math.rad(10), math.rad(-8), 0))
		createPart(model, "RightHand", Vector3.new(0.22, 0.22, 0.26), gloveColor, Enum.Material.SmoothPlastic, CFrame.new(0.36, -0.28, -0.98))
		createPart(model, "KnifeHandle", Vector3.new(0.08, 0.12, 0.34), Color3.fromRGB(25, 25, 28), Enum.Material.Metal, CFrame.new(0.34, -0.22, -1.06) * CFrame.Angles(math.rad(25), 0, 0))
		local blade = createPart(model, "KnifeBlade", Vector3.new(0.03, 0.11, 0.62), Color3.fromRGB(195, 205, 220), Enum.Material.Metal, CFrame.new(0.34, -0.06, -1.42) * CFrame.Angles(math.rad(25), 0, 0))
		muzzlePart = blade
		return
	end

	if weaponId == "Ghost" or weaponId == "Sheriff" then
		local isGhost = weaponId == "Ghost"
		local bodyColor = if isGhost then Color3.fromRGB(42, 46, 54) else Color3.fromRGB(155, 162, 172)

		-- Two-handed pistol grip
		createPart(model, "RightArm", Vector3.new(0.23, 0.23, 1.0), sleeveColor, Enum.Material.SmoothPlastic, CFrame.new(0.34, -0.42, -0.42) * CFrame.Angles(math.rad(12), math.rad(-10), 0))
		createPart(model, "LeftArm", Vector3.new(0.22, 0.22, 1.05), sleeveColor, Enum.Material.SmoothPlastic, CFrame.new(-0.24, -0.44, -0.46) * CFrame.Angles(math.rad(14), math.rad(18), 0))
		createPart(model, "Grip", Vector3.new(0.11, 0.30, 0.15), gloveColor, Enum.Material.SmoothPlastic, CFrame.new(0.06, -0.34, -0.96) * CFrame.Angles(math.rad(-16), 0, 0))
		createPart(model, "Slide", Vector3.new(0.13, 0.15, 0.68), bodyColor, Enum.Material.Metal, CFrame.new(0.06, -0.18, -1.12))

		if isGhost then
			-- Long suppressor
			createPart(model, "Suppressor", Vector3.new(0.10, 0.10, 0.52), Color3.fromRGB(28, 30, 34), Enum.Material.Metal, CFrame.new(0.06, -0.17, -1.68))
			muzzlePart = createPart(model, "Muzzle", Vector3.new(0.06, 0.06, 0.06), Color3.fromRGB(255, 200, 100), Enum.Material.Neon, CFrame.new(0.06, -0.17, -1.96))
		else
			-- Revolver cylinder + heavy barrel
			createPart(model, "Cylinder", Vector3.new(0.17, 0.17, 0.22), gunDark, Enum.Material.Metal, CFrame.new(0.06, -0.20, -1.06))
			muzzlePart = createPart(model, "Muzzle", Vector3.new(0.06, 0.06, 0.06), Color3.fromRGB(255, 200, 100), Enum.Material.Neon, CFrame.new(0.06, -0.17, -1.48))
		end
	else
		-- Rifle silhouette (Vandal / Phantom)
		local isPhantom = weaponId == "Phantom"
		local receiverColor = if isPhantom then Color3.fromRGB(36, 40, 48) else Color3.fromRGB(54, 46, 42)
		local furnitureColor = if isPhantom then Color3.fromRGB(26, 28, 34) else Color3.fromRGB(115, 74, 48)

		createPart(model, "RightArm", Vector3.new(0.24, 0.24, 0.95), sleeveColor, Enum.Material.SmoothPlastic, CFrame.new(0.36, -0.44, -0.35) * CFrame.Angles(math.rad(14), math.rad(-12), 0))
		createPart(model, "LeftArm", Vector3.new(0.23, 0.23, 1.15), sleeveColor, Enum.Material.SmoothPlastic, CFrame.new(-0.26, -0.40, -0.68) * CFrame.Angles(math.rad(10), math.rad(22), 0))

		createPart(model, "Stock", Vector3.new(0.13, 0.22, 0.55), furnitureColor, Enum.Material.SmoothPlastic, CFrame.new(0.0, -0.24, -0.65))
		createPart(model, "Receiver", Vector3.new(0.15, 0.20, 0.78), receiverColor, Enum.Material.Metal, CFrame.new(0.0, -0.20, -1.18))
		createPart(model, "Magazine", Vector3.new(0.11, 0.42, 0.18), gunDark, Enum.Material.Metal, CFrame.new(0.0, -0.44, -1.22) * CFrame.Angles(math.rad(14), 0, 0))
		createPart(model, "Handguard", Vector3.new(0.14, 0.17, 0.65), furnitureColor, Enum.Material.SmoothPlastic, CFrame.new(0.0, -0.19, -1.82))

		-- Holo sight frame on top rail
		createPart(model, "OpticBase", Vector3.new(0.13, 0.05, 0.24), gunAccent, Enum.Material.Metal, CFrame.new(0.0, -0.08, -1.14))
		createPart(model, "OpticHood", Vector3.new(0.13, 0.09, 0.18), gunDark, Enum.Material.Metal, CFrame.new(0.0, -0.02, -1.14))

		if isPhantom then
			createPart(model, "Barrel", Vector3.new(0.09, 0.09, 0.55), Color3.fromRGB(24, 26, 30), Enum.Material.Metal, CFrame.new(0.0, -0.18, -2.38))
			muzzlePart = createPart(model, "Muzzle", Vector3.new(0.07, 0.07, 0.07), Color3.fromRGB(255, 210, 120), Enum.Material.Neon, CFrame.new(0.0, -0.18, -2.68))
		else
			createPart(model, "Barrel", Vector3.new(0.06, 0.06, 0.48), gunDark, Enum.Material.Metal, CFrame.new(0.0, -0.18, -2.34))
			muzzlePart = createPart(model, "Muzzle", Vector3.new(0.07, 0.07, 0.07), Color3.fromRGB(255, 210, 120), Enum.Material.Neon, CFrame.new(0.0, -0.18, -2.60))
		end
	end

	if muzzlePart then
		muzzlePart.Transparency = 1
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 195, 95)
		light.Range = 9
		light.Brightness = 0
		light.Enabled = false
		light.Parent = muzzlePart
		muzzleFlashLight = light
	end
end

function ViewmodelController.SetWeapon(weaponId: string?)
	if not weaponId then
		destroyViewmodel()
		return
	end
	if currentBuiltWeaponId == weaponId and viewmodel and viewmodel.Parent then
		return
	end

	destroyViewmodel()

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local model = Instance.new("Model")
	model.Name = "FirstPersonViewmodel"

	local root = createPart(model, "Root", Vector3.new(0.1, 0.1, 0.1), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, CFrame.identity)
	root.Transparency = 1
	model.PrimaryPart = root

	viewmodel = model
	rootPart = root
	currentBuiltWeaponId = weaponId

	buildWeaponParts(model, weaponId)
	model.Parent = camera

	-- Trigger equip pull-out animation
	equipAlpha = 1.0
end

function ViewmodelController.SetReloading(reloading: boolean)
	isReloadingState = reloading
end

function ViewmodelController.PlayShotKick(stats: WeaponStats)
	if stats.Category == "Melee" then
		kickBack = -0.35
		kickPitch = math.rad(-22)
		return
	end

	kickBack = math.clamp(kickBack + 0.14, 0, 0.28)
	kickPitch = math.clamp(kickPitch + math.rad(4.2), 0, math.rad(14))
	flashTimer = 0.045
end

function ViewmodelController.GetMuzzleWorldPosition(): Vector3?
	if muzzlePart and muzzlePart.Parent then
		return muzzlePart.Position
	end
	return nil
end

local function onRenderStep(dt: number)
	local camera = workspace.CurrentCamera
	local model = viewmodel
	local root = rootPart

	if not camera or not model or not root then
		return
	end

	local character = localPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 then
		destroyViewmodel()
		return
	end

	if model.Parent ~= camera then
		model.Parent = camera
	end

	-- Mouse sway
	local mouseDelta = UserInputService:GetMouseDelta()
	local targetSway = Vector2.new(
		math.clamp(-mouseDelta.X * 0.0022, -0.06, 0.06),
		math.clamp(mouseDelta.Y * 0.0022, -0.06, 0.06)
	)
	swayOffset = swayOffset:Lerp(targetSway, math.clamp(dt * 12, 0, 1))

	-- Walk / run bobbing
	local speed = MovementController.GetHorizontalSpeed()
	local isGrounded = MovementController.IsGrounded()
	local bobOffset = Vector3.zero
	if isGrounded and speed > 1.0 then
		bobTimer += dt * (6.5 + speed * 0.42)
		local bobScale = math.clamp(speed / 16, 0, 1.2) * (1 - adsAlpha * 0.72)
		bobOffset = Vector3.new(
			math.cos(bobTimer * 0.5) * 0.022 * bobScale,
			math.abs(math.sin(bobTimer)) * -0.024 * bobScale,
			0
		)
	else
		bobTimer = 0
	end

	-- ADS alignment (centers rifle sights)
	local targetADS = if CameraController.IsADS() then 1.0 else 0.0
	adsAlpha += (targetADS - adsAlpha) * math.clamp(dt * 14, 0, 1)

	-- Equip and reload animations
	equipAlpha = math.max(0, equipAlpha - dt * 2.8)
	local targetReload = if isReloadingState then 1.0 else 0.0
	reloadAlpha += (targetReload - reloadAlpha) * math.clamp(dt * 10, 0, 1)

	-- Recoil kick recovery
	kickBack += (0 - kickBack) * math.clamp(dt * 18, 0, 1)
	kickPitch += (0 - kickPitch) * math.clamp(dt * 18, 0, 1)

	-- Muzzle flash decay
	if muzzlePart and muzzleFlashLight then
		if flashTimer > 0 then
			flashTimer -= dt
			muzzlePart.Transparency = 0.15
			muzzleFlashLight.Enabled = true
			muzzleFlashLight.Brightness = 2.5
		else
			muzzlePart.Transparency = 1
			muzzleFlashLight.Enabled = false
			muzzleFlashLight.Brightness = 0
		end
	end

	-- Base hipfire offset vs ADS centered offset
	local hipOffset = Vector3.new(0.24, -0.04, 0.05)
	local adsOffset = Vector3.new(0.0, 0.11, 0.16)
	local stancePos = hipOffset:Lerp(adsOffset, adsAlpha)

	local equipDrop = equipAlpha * -0.45
	local reloadDrop = reloadAlpha * -0.22
	local finalPos = stancePos + bobOffset + Vector3.new(swayOffset.X, swayOffset.Y + equipDrop + reloadDrop, kickBack)

	local finalRot = CFrame.Angles(
		kickPitch + swayOffset.Y * 1.4 - equipAlpha * 0.65 - reloadAlpha * 0.35,
		swayOffset.X * 1.6,
		reloadAlpha * 0.55 - swayOffset.X * 1.2
	)

	local rootWorldCF = camera.CFrame * CFrame.new(finalPos) * finalRot
	root.CFrame = rootWorldCF

	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") and child ~= root then
			local localOffset = child:GetAttribute("LocalOffset")
			if typeof(localOffset) == "CFrame" then
				child.CFrame = rootWorldCF * localOffset
			end
		end
	end
end

function ViewmodelController.Init()
	table.insert(connections, localPlayer.CharacterRemoving:Connect(destroyViewmodel))
	RunService:BindToRenderStep("TacticalViewmodel", Enum.RenderPriority.Camera.Value + 2, onRenderStep)
end

return ViewmodelController
