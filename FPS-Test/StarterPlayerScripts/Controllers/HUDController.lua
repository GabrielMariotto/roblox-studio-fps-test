--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local SpreadMath = require(ReplicatedStorage.Shared.SpreadMath)
local WeaponController = require(script.Parent.WeaponController)

type BuyButtonEntry = {
	Button: TextButton,
	CostLabel: TextLabel,
	ItemId: string,
	BaseCost: number,
}

local HUDController = {}

local localPlayer = Players.LocalPlayer

-- UI Element references
local screenGui: ScreenGui
local crosshairTop: Frame
local crosshairBottom: Frame
local crosshairLeft: Frame
local crosshairRight: Frame
local hitMarkerContainer: Frame
local hitMarkerLines: { Frame } = {}

local atkScoreLabel: TextLabel
local defScoreLabel: TextLabel
local timerLabel: TextLabel
local phaseBannerLabel: TextLabel

local hpLabel: TextLabel
local hpBarFill: Frame
local armorLabel: TextLabel

local weaponNameLabel: TextLabel
local ammoLabel: TextLabel
local slotLabels: { [number]: TextLabel } = {}

local killFeedContainer: Frame
local buyMenuFrame: Frame
local buyCreditsLabel: TextLabel
local buyButtons: { BuyButtonEntry } = {}

-- State tracking
local hitMarkerAlpha = 0.0
local buyMenuOpen = false
local canOpenBuyMenu = true
local currentCredits = 0
local currentArmor = 0
local currentEquippedSlot = 2
local currentLoadout: { [number]: string } = {}
local healthConn: RBXScriptConnection? = nil

local function makeCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeStroke(parent: GuiObject, color: Color3, thickness: number, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.Parent = parent
end

local function refreshBuyMenuButtons()
	for _, entry in ipairs(buyButtons) do
		local itemId = entry.ItemId
		local isOwned = false
		local isReplace = false
		local effectiveCost = entry.BaseCost

		if itemId == "LightArmor" then
			isOwned = currentArmor >= GameConfig.LightArmorMax
		elseif itemId == "HeavyArmor" then
			isOwned = currentArmor >= GameConfig.HeavyArmorMax
			if currentArmor == GameConfig.LightArmorMax then
				effectiveCost = GameConfig.HeavyArmorCost - GameConfig.LightArmorCost
			end
		else
			local stats = WeaponConfig.Get(itemId)
			if stats then
				local existingInSlot = currentLoadout[stats.Slot]
				if existingInSlot == stats.Id then
					isOwned = true
				elseif existingInSlot ~= nil then
					isReplace = true
				end
			end
		end

		if isOwned then
			entry.CostLabel.Text = "EQUIPPED"
			entry.CostLabel.TextColor3 = Color3.fromRGB(150, 165, 185)
			entry.Button.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
		elseif currentCredits < effectiveCost then
			entry.CostLabel.Text = string.format("$%d", effectiveCost)
			entry.CostLabel.TextColor3 = Color3.fromRGB(235, 95, 95)
			entry.Button.BackgroundColor3 = Color3.fromRGB(34, 40, 50)
		elseif isReplace then
			entry.CostLabel.Text = string.format("REPLACE $%d", effectiveCost)
			entry.CostLabel.TextColor3 = Color3.fromRGB(255, 210, 110)
			entry.Button.BackgroundColor3 = Color3.fromRGB(34, 40, 50)
		else
			entry.CostLabel.Text = string.format("$%d", effectiveCost)
			entry.CostLabel.TextColor3 = Color3.fromRGB(115, 235, 170)
			entry.Button.BackgroundColor3 = Color3.fromRGB(34, 40, 50)
		end
	end
end

local function setBuyMenuVisible(visible: boolean)
	buyMenuOpen = visible
	buyMenuFrame.Visible = visible
	UserInputService.MouseIconEnabled = visible
	if visible then
		refreshBuyMenuButtons()
	end
end

local function refreshSlotStrip()
	for slot = 1, 3 do
		local label = slotLabels[slot]
		if not label then
			continue
		end
		local wId = currentLoadout[slot]
		local stats = if wId then WeaponConfig.Get(wId) else nil
		local display = if stats then string.upper(stats.DisplayName) else "EMPTY"
		label.Text = string.format("[%d] %s", slot, display)

		if slot == currentEquippedSlot then
			label.TextColor3 = Color3.fromRGB(255, 255, 255)
			label.BackgroundTransparency = 0.35
		else
			label.TextColor3 = Color3.fromRGB(165, 175, 190)
			label.BackgroundTransparency = 0.75
		end
	end
end

local function createBuyButton(parent: Instance, title: string, baseCost: number, itemId: string, layoutOrder: number)
	local btn = Instance.new("TextButton")
	btn.Name = "Buy_" .. itemId
	btn.Size = UDim2.new(1, 0, 0, 44)
	btn.BackgroundColor3 = Color3.fromRGB(34, 40, 50)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Text = ""
	btn.LayoutOrder = layoutOrder
	btn.ZIndex = 7
	btn.Parent = parent
	makeCorner(btn, 6)
	makeStroke(btn, Color3.fromRGB(70, 82, 102), 1, 0.3)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.55, 0, 1, 0)
	nameLbl.Position = UDim2.new(0, 12, 0, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 14
	nameLbl.TextColor3 = Color3.fromRGB(240, 244, 250)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Text = title
	nameLbl.ZIndex = 8
	nameLbl.Parent = btn

	local costLbl = Instance.new("TextLabel")
	costLbl.Size = UDim2.new(0.45, -12, 1, 0)
	costLbl.Position = UDim2.new(0.55, 0, 0, 0)
	costLbl.BackgroundTransparency = 1
	costLbl.Font = Enum.Font.GothamMedium
	costLbl.TextSize = 13
	costLbl.TextColor3 = Color3.fromRGB(115, 235, 170)
	costLbl.TextXAlignment = Enum.TextXAlignment.Right
	costLbl.Text = string.format("$%d", baseCost)
	costLbl.ZIndex = 8
	costLbl.Parent = btn

	table.insert(buyButtons, {
		Button = btn,
		CostLabel = costLbl,
		ItemId = itemId,
		BaseCost = baseCost,
	})

	btn.MouseButton1Click:Connect(function()
		Remotes.BuyWeapon:FireServer(itemId)
	end)
end

local function buildBuyColumn(parent: Instance, headerTitle: string, xScale: number): Frame
	local col = Instance.new("Frame")
	col.Size = UDim2.new(0.31, 0, 1, -74)
	col.Position = UDim2.new(xScale, 0, 0, 62)
	col.BackgroundColor3 = Color3.fromRGB(22, 26, 33)
	col.BorderSizePixel = 0
	col.ZIndex = 5
	col.Parent = parent
	makeCorner(col, 8)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -16, 0, 32)
	header.Position = UDim2.new(0, 8, 0, 6)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBold
	header.TextSize = 13
	header.TextColor3 = Color3.fromRGB(160, 175, 195)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Text = headerTitle
	header.ZIndex = 6
	header.Parent = col

	local listContainer = Instance.new("Frame")
	listContainer.Size = UDim2.new(1, -16, 1, -46)
	listContainer.Position = UDim2.new(0, 8, 0, 40)
	listContainer.BackgroundTransparency = 1
	listContainer.ZIndex = 6
	listContainer.Parent = col

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listContainer

	return listContainer
end

local function buildInterface()
	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "TacticalHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	screenGui = gui

	-- 1. Dynamic Crosshair
	local chColor = Color3.fromRGB(80, 255, 150)
	local function makeTick(name: string, size: UDim2): Frame
		local tick = Instance.new("Frame")
		tick.Name = name
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Size = size
		tick.BackgroundColor3 = chColor
		tick.BorderSizePixel = 0
		tick.Parent = gui
		makeStroke(tick, Color3.new(0, 0, 0), 1, 0.35)
		return tick
	end

	local dot = makeTick("CenterDot", UDim2.fromOffset(3, 3))
	dot.Position = UDim2.fromScale(0.5, 0.5)

	crosshairTop = makeTick("TopTick", UDim2.fromOffset(2, 9))
	crosshairBottom = makeTick("BottomTick", UDim2.fromOffset(2, 9))
	crosshairLeft = makeTick("LeftTick", UDim2.fromOffset(9, 2))
	crosshairRight = makeTick("RightTick", UDim2.fromOffset(9, 2))

	-- 2. Hit Marker X
	local hm = Instance.new("Frame")
	hm.Name = "HitMarker"
	hm.AnchorPoint = Vector2.new(0.5, 0.5)
	hm.Position = UDim2.fromScale(0.5, 0.5)
	hm.Size = UDim2.fromOffset(28, 28)
	hm.BackgroundTransparency = 1
	hm.Parent = gui
	hitMarkerContainer = hm

	local angles = { 45, -45 }
	local offsets = {
		Vector2.new(-7, -7),
		Vector2.new(7, 7),
		Vector2.new(7, -7),
		Vector2.new(-7, 7),
	}
	for i = 1, 4 do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.fromOffset(8, 2)
		line.Position = UDim2.new(0.5, offsets[i].X, 0.5, offsets[i].Y)
		line.Rotation = if i <= 2 then angles[1] else angles[2]
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.Parent = hm
		table.insert(hitMarkerLines, line)
	end

	-- 3. Top Match Scoreboard & Timer
	local topBar = Instance.new("Frame")
	topBar.Name = "TopScoreBar"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 14)
	topBar.Size = UDim2.fromOffset(270, 44)
	topBar.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	topBar.BackgroundTransparency = 0.2
	topBar.BorderSizePixel = 0
	topBar.Parent = gui
	makeCorner(topBar, 8)
	makeStroke(topBar, Color3.fromRGB(65, 75, 92), 1, 0.3)

	atkScoreLabel = Instance.new("TextLabel")
	atkScoreLabel.Size = UDim2.new(0.3, 0, 1, 0)
	atkScoreLabel.Position = UDim2.new(0, 0, 0, 0)
	atkScoreLabel.BackgroundTransparency = 1
	atkScoreLabel.Font = Enum.Font.GothamBlack
	atkScoreLabel.TextSize = 22
	atkScoreLabel.TextColor3 = Color3.fromRGB(255, 95, 95)
	atkScoreLabel.Text = "0"
	atkScoreLabel.Parent = topBar

	timerLabel = Instance.new("TextLabel")
	timerLabel.Size = UDim2.new(0.4, 0, 1, 0)
	timerLabel.Position = UDim2.new(0.3, 0, 0, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.GothamBold
	timerLabel.TextSize = 20
	timerLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
	timerLabel.Text = "WARMUP"
	timerLabel.Parent = topBar

	defScoreLabel = Instance.new("TextLabel")
	defScoreLabel.Size = UDim2.new(0.3, 0, 1, 0)
	defScoreLabel.Position = UDim2.new(0.7, 0, 0, 0)
	defScoreLabel.BackgroundTransparency = 1
	defScoreLabel.Font = Enum.Font.GothamBlack
	defScoreLabel.TextSize = 22
	defScoreLabel.TextColor3 = Color3.fromRGB(80, 220, 190)
	defScoreLabel.Text = "0"
	defScoreLabel.Parent = topBar

	phaseBannerLabel = Instance.new("TextLabel")
	phaseBannerLabel.AnchorPoint = Vector2.new(0.5, 0)
	phaseBannerLabel.Position = UDim2.new(0.5, 0, 0, 64)
	phaseBannerLabel.Size = UDim2.fromOffset(520, 26)
	phaseBannerLabel.BackgroundTransparency = 1
	phaseBannerLabel.Font = Enum.Font.GothamBold
	phaseBannerLabel.TextSize = 13
	phaseBannerLabel.TextColor3 = Color3.fromRGB(255, 220, 120)
	phaseBannerLabel.Text = "WARMUP - [B] SHOP  |  [G] DROP WEAPON"
	phaseBannerLabel.Parent = gui

	-- 4. Bottom-Left Vitals (HP & Armor)
	local vitalsPanel = Instance.new("Frame")
	vitalsPanel.Name = "VitalsPanel"
	vitalsPanel.AnchorPoint = Vector2.new(0, 1)
	vitalsPanel.Position = UDim2.new(0, 24, 1, -24)
	vitalsPanel.Size = UDim2.fromOffset(250, 68)
	vitalsPanel.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	vitalsPanel.BackgroundTransparency = 0.25
	vitalsPanel.BorderSizePixel = 0
	vitalsPanel.Parent = gui
	makeCorner(vitalsPanel, 8)
	makeStroke(vitalsPanel, Color3.fromRGB(65, 75, 92), 1, 0.35)

	hpLabel = Instance.new("TextLabel")
	hpLabel.Size = UDim2.new(0.55, 0, 0, 36)
	hpLabel.Position = UDim2.new(0, 14, 0, 6)
	hpLabel.BackgroundTransparency = 1
	hpLabel.Font = Enum.Font.GothamBlack
	hpLabel.TextSize = 28
	hpLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
	hpLabel.TextXAlignment = Enum.TextXAlignment.Left
	hpLabel.Text = "100"
	hpLabel.Parent = vitalsPanel

	armorLabel = Instance.new("TextLabel")
	armorLabel.Size = UDim2.new(0.45, -14, 0, 36)
	armorLabel.Position = UDim2.new(0.55, 0, 0, 6)
	armorLabel.BackgroundTransparency = 1
	armorLabel.Font = Enum.Font.GothamBold
	armorLabel.TextSize = 18
	armorLabel.TextColor3 = Color3.fromRGB(115, 200, 255)
	armorLabel.TextXAlignment = Enum.TextXAlignment.Right
	armorLabel.Text = "SHIELD 0"
	armorLabel.Parent = vitalsPanel

	local hpBarBg = Instance.new("Frame")
	hpBarBg.Size = UDim2.new(1, -28, 0, 8)
	hpBarBg.Position = UDim2.new(0, 14, 1, -18)
	hpBarBg.BackgroundColor3 = Color3.fromRGB(40, 46, 56)
	hpBarBg.BorderSizePixel = 0
	hpBarBg.Parent = vitalsPanel
	makeCorner(hpBarBg, 4)

	hpBarFill = Instance.new("Frame")
	hpBarFill.Size = UDim2.fromScale(1, 1)
	hpBarFill.BackgroundColor3 = Color3.fromRGB(90, 235, 160)
	hpBarFill.BorderSizePixel = 0
	hpBarFill.Parent = hpBarBg
	makeCorner(hpBarFill, 4)

	-- 5. Bottom-Right Weapon & Ammo Panel
	local weaponPanel = Instance.new("Frame")
	weaponPanel.Name = "WeaponPanel"
	weaponPanel.AnchorPoint = Vector2.new(1, 1)
	weaponPanel.Position = UDim2.new(1, -24, 1, -24)
	weaponPanel.Size = UDim2.fromOffset(265, 118)
	weaponPanel.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	weaponPanel.BackgroundTransparency = 0.25
	weaponPanel.BorderSizePixel = 0
	weaponPanel.Parent = gui
	makeCorner(weaponPanel, 8)
	makeStroke(weaponPanel, Color3.fromRGB(65, 75, 92), 1, 0.35)

	weaponNameLabel = Instance.new("TextLabel")
	weaponNameLabel.Size = UDim2.new(1, -24, 0, 22)
	weaponNameLabel.Position = UDim2.new(0, 12, 0, 8)
	weaponNameLabel.BackgroundTransparency = 1
	weaponNameLabel.Font = Enum.Font.GothamBold
	weaponNameLabel.TextSize = 14
	weaponNameLabel.TextColor3 = Color3.fromRGB(175, 188, 208)
	weaponNameLabel.TextXAlignment = Enum.TextXAlignment.Right
	weaponNameLabel.Text = "GHOST"
	weaponNameLabel.Parent = weaponPanel

	ammoLabel = Instance.new("TextLabel")
	ammoLabel.Size = UDim2.new(1, -24, 0, 34)
	ammoLabel.Position = UDim2.new(0, 12, 0, 28)
	ammoLabel.BackgroundTransparency = 1
	ammoLabel.Font = Enum.Font.GothamBlack
	ammoLabel.TextSize = 26
	ammoLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
	ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
	ammoLabel.Text = "15 / 45"
	ammoLabel.Parent = weaponPanel

	for slot = 1, 3 do
		local slotLbl = Instance.new("TextLabel")
		slotLbl.Size = UDim2.new(1, -24, 0, 15)
		slotLbl.Position = UDim2.new(0, 12, 0, 62 + (slot - 1) * 17)
		slotLbl.BackgroundColor3 = Color3.fromRGB(45, 55, 70)
		slotLbl.BackgroundTransparency = 0.75
		slotLbl.BorderSizePixel = 0
		slotLbl.Font = Enum.Font.GothamMedium
		slotLbl.TextSize = 11
		slotLbl.TextColor3 = Color3.fromRGB(165, 175, 190)
		slotLbl.TextXAlignment = Enum.TextXAlignment.Right
		slotLbl.Text = string.format("[%d] EMPTY", slot)
		slotLbl.Parent = weaponPanel
		slotLabels[slot] = slotLbl
	end

	-- 6. Top-Right Kill Feed
	local kf = Instance.new("Frame")
	kf.Name = "KillFeed"
	kf.AnchorPoint = Vector2.new(1, 0)
	kf.Position = UDim2.new(1, -20, 0, 18)
	kf.Size = UDim2.fromOffset(300, 160)
	kf.BackgroundTransparency = 1
	kf.Parent = gui
	killFeedContainer = kf

	local kfLayout = Instance.new("UIListLayout")
	kfLayout.Padding = UDim.new(0, 4)
	kfLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	kfLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	kfLayout.Parent = kf

	-- 7. Buy Menu Overlay ([B] key)
	local shop = Instance.new("Frame")
	shop.Name = "BuyMenu"
	shop.AnchorPoint = Vector2.new(0.5, 0.5)
	shop.Position = UDim2.fromScale(0.5, 0.5)
	shop.Size = UDim2.fromOffset(720, 360)
	shop.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
	shop.BackgroundTransparency = 0.08
	shop.BorderSizePixel = 0
	shop.Visible = false
	shop.ZIndex = 20
	shop.Parent = gui
	makeCorner(shop, 10)
	makeStroke(shop, Color3.fromRGB(85, 100, 125), 1.5, 0.2)
	buyMenuFrame = shop

	local modalUnlock = Instance.new("TextButton")
	modalUnlock.Name = "ModalCursorUnlock"
	modalUnlock.Size = UDim2.fromScale(1, 1)
	modalUnlock.BackgroundTransparency = 1
	modalUnlock.Text = ""
	modalUnlock.Modal = true
	modalUnlock.Active = false
	modalUnlock.ZIndex = 1
	modalUnlock.Parent = shop

	local shopTitle = Instance.new("TextLabel")
	shopTitle.Size = UDim2.new(0.6, 0, 0, 44)
	shopTitle.Position = UDim2.new(0, 20, 0, 8)
	shopTitle.BackgroundTransparency = 1
	shopTitle.Font = Enum.Font.GothamBlack
	shopTitle.TextSize = 18
	shopTitle.TextColor3 = Color3.fromRGB(245, 248, 255)
	shopTitle.TextXAlignment = Enum.TextXAlignment.Left
	shopTitle.Text = "ARMORY  [B CLOSE | G DROP]"
	shopTitle.ZIndex = 6
	shopTitle.Parent = shop

	buyCreditsLabel = Instance.new("TextLabel")
	buyCreditsLabel.Size = UDim2.new(0.4, -20, 0, 44)
	buyCreditsLabel.Position = UDim2.new(0.6, 0, 0, 8)
	buyCreditsLabel.BackgroundTransparency = 1
	buyCreditsLabel.Font = Enum.Font.GothamBlack
	buyCreditsLabel.TextSize = 18
	buyCreditsLabel.TextColor3 = Color3.fromRGB(115, 235, 170)
	buyCreditsLabel.TextXAlignment = Enum.TextXAlignment.Right
	buyCreditsLabel.Text = "CREDITS: $800"
	buyCreditsLabel.ZIndex = 6
	buyCreditsLabel.Parent = shop

	local sidearmCol = buildBuyColumn(shop, "SIDEARMS", 0.02)
	createBuyButton(sidearmCol, "Ghost", 500, "Ghost", 1)
	createBuyButton(sidearmCol, "Sheriff", 800, "Sheriff", 2)

	local rifleCol = buildBuyColumn(shop, "RIFLES", 0.345)
	createBuyButton(rifleCol, "Vandal", 2900, "Vandal", 1)
	createBuyButton(rifleCol, "Phantom", 2900, "Phantom", 2)

	local shieldCol = buildBuyColumn(shop, "SHIELDS", 0.67)
	createBuyButton(shieldCol, "Light Shield (+25)", GameConfig.LightArmorCost, "LightArmor", 1)
	createBuyButton(shieldCol, "Heavy Shield (+50)", GameConfig.HeavyArmorCost, "HeavyArmor", 2)
end

local function bindCharacterVitals(character: Model)
	if healthConn then
		healthConn:Disconnect()
		healthConn = nil
	end

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local function updateHP()
		local hp = math.max(0, math.ceil(humanoid.Health))
		local maxHp = math.max(1, humanoid.MaxHealth)
		local ratio = math.clamp(hp / maxHp, 0, 1)

		hpLabel.Text = tostring(hp)
		hpBarFill.Size = UDim2.fromScale(ratio, 1)
		if hp <= 25 then
			hpBarFill.BackgroundColor3 = Color3.fromRGB(255, 75, 75)
			hpLabel.TextColor3 = Color3.fromRGB(255, 95, 95)
		else
			hpBarFill.BackgroundColor3 = Color3.fromRGB(90, 235, 160)
			hpLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
		end
	end

	updateHP()
	healthConn = humanoid.HealthChanged:Connect(updateHP)
end

local function addKillFeedEntry(killerName: string, victimName: string, weaponId: string, isHeadshot: boolean)
	local row = Instance.new("TextLabel")
	row.Size = UDim2.fromOffset(290, 24)
	row.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	row.BackgroundTransparency = 0.25
	row.BorderSizePixel = 0
	row.Font = Enum.Font.GothamBold
	row.TextSize = 12
	row.TextColor3 = if isHeadshot then Color3.fromRGB(255, 110, 110) else Color3.fromRGB(235, 240, 248)
	local hsTag = if isHeadshot then " [HS]" else ""
	row.Text = string.format("  %s  [%s%s]  %s  ", killerName, string.upper(weaponId), hsTag, victimName)
	row.Parent = killFeedContainer
	makeCorner(row, 4)

	task.delay(5, function()
		if row.Parent then
			row:Destroy()
		end
	end)
end

local function onStateSync(payload: any)
	if typeof(payload) ~= "table" then
		return
	end

	if typeof(payload.Credits) == "number" then
		currentCredits = payload.Credits
		buyCreditsLabel.Text = string.format("CREDITS: $%d", currentCredits)
	end
	if typeof(payload.Armor) == "number" then
		currentArmor = payload.Armor
		armorLabel.Text = string.format("SHIELD %d", currentArmor)
	end
	if typeof(payload.Loadout) == "table" then
		local parsed: { [number]: string } = {}
		for slot = 1, 3 do
			local weaponId = payload.Loadout[tostring(slot)] or payload.Loadout[slot]
			if typeof(weaponId) == "string" then
				parsed[slot] = weaponId
			end
		end
		currentLoadout = parsed
	end
	if typeof(payload.EquippedSlot) == "number" then
		currentEquippedSlot = payload.EquippedSlot
	end
	refreshSlotStrip()
	refreshBuyMenuButtons()
end

local function onRoundStateChanged(phase: string, timeLeft: number, meta: any)
	if typeof(meta) == "table" then
		if typeof(meta.Attackers) == "number" then
			atkScoreLabel.Text = tostring(meta.Attackers)
		end
		if typeof(meta.Defenders) == "number" then
			defScoreLabel.Text = tostring(meta.Defenders)
		end
		if typeof(meta.Banner) == "string" and meta.Banner ~= "" then
			phaseBannerLabel.Text = meta.Banner
		end
	end

	if phase == "Waiting" then
		timerLabel.Text = "WARMUP"
	else
		local mins = math.floor(timeLeft / 60)
		local secs = timeLeft % 60
		timerLabel.Text = string.format("%d:%02d", mins, secs)
	end

	canOpenBuyMenu = (phase == "Waiting" or phase == "BuyPhase")
	if not canOpenBuyMenu and buyMenuOpen then
		setBuyMenuVisible(false)
	end
end

local function onHitConfirmed(isHeadshot: boolean)
	hitMarkerAlpha = 1.0
	local color = if isHeadshot then Color3.fromRGB(255, 65, 65) else Color3.new(1, 1, 1)
	for _, line in ipairs(hitMarkerLines) do
		line.BackgroundColor3 = color
	end
end

local function onRenderStepped(dt: number)
	local camera = workspace.CurrentCamera
	if camera then
		local spreadDeg = WeaponController.GetCurrentSpreadDegrees()
		local gapPx = SpreadMath.SpreadToCrosshairPixels(spreadDeg, camera.FieldOfView, camera.ViewportSize.Y)

		crosshairTop.Position = UDim2.new(0.5, 0, 0.5, -(gapPx + 4))
		crosshairBottom.Position = UDim2.new(0.5, 0, 0.5, gapPx + 4)
		crosshairLeft.Position = UDim2.new(0.5, -(gapPx + 4), 0.5, 0)
		crosshairRight.Position = UDim2.new(0.5, gapPx + 4, 0.5, 0)
	end

	local stats = WeaponController.GetEquippedStats()
	local mag, reserve, reloading = WeaponController.GetAmmoState()
	if stats then
		weaponNameLabel.Text = string.upper(stats.DisplayName)
		if stats.Category == "Melee" then
			ammoLabel.Text = "MELEE"
			ammoLabel.TextColor3 = Color3.fromRGB(200, 210, 225)
		elseif reloading then
			ammoLabel.Text = "RELOADING..."
			ammoLabel.TextColor3 = Color3.fromRGB(255, 205, 95)
		else
			ammoLabel.Text = string.format("%d / %d", mag, reserve)
			if mag <= math.ceil(stats.MagSize * 0.25) then
				ammoLabel.TextColor3 = Color3.fromRGB(255, 95, 95)
			else
				ammoLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
			end
		end
	end

	if hitMarkerAlpha > 0 then
		hitMarkerAlpha = math.max(0, hitMarkerAlpha - dt * 5.5)
		local transparency = 1 - hitMarkerAlpha
		for _, line in ipairs(hitMarkerLines) do
			line.BackgroundTransparency = transparency
		end
	end
end

function HUDController.Init()
	buildInterface()

	Remotes.StateSync.OnClientEvent:Connect(onStateSync)
	Remotes.RoundStateChanged.OnClientEvent:Connect(onRoundStateChanged)
	Remotes.HitConfirmed.OnClientEvent:Connect(onHitConfirmed)
	Remotes.KillFeed.OnClientEvent:Connect(addKillFeedEntry)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			if buyMenuOpen then
				setBuyMenuVisible(false)
			elseif canOpenBuyMenu then
				setBuyMenuVisible(true)
			else
				phaseBannerLabel.Text = "BUY PHASE CLOSED - WAIT FOR NEXT ROUND"
			end
		end
	end)

	localPlayer.CharacterAdded:Connect(bindCharacterVitals)
	if localPlayer.Character then
		bindCharacterVitals(localPlayer.Character)
	end

	RunService.RenderStepped:Connect(onRenderStepped)
end

return HUDController
