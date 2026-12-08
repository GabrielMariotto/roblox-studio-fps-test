--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.WeaponConfig)
local CombatService = require(ServerScriptService.Systems.CombatService)

local EconomyService = {}

local playerCredits: { [Player]: number } = {}
local lossStreaks: { [string]: number } = {
	[GameConfig.TeamAttackers] = 0,
	[GameConfig.TeamDefenders] = 0,
}
local buyPhaseActive = true

function EconomyService.SetBuyPhaseActive(active: boolean)
	buyPhaseActive = active
end

function EconomyService.GetCredits(player: Player): number
	return playerCredits[player] or 0
end

function EconomyService.SyncCredits(player: Player)
	Remotes.StateSync:FireClient(player, {
		Credits = EconomyService.GetCredits(player),
	})
end

function EconomyService.SetCredits(player: Player, amount: number)
	local clamped = math.clamp(math.floor(amount), 0, GameConfig.MaxCredits)
	playerCredits[player] = clamped
	EconomyService.SyncCredits(player)
end

function EconomyService.AddCredits(player: Player, delta: number)
	EconomyService.SetCredits(player, EconomyService.GetCredits(player) + delta)
end

function EconomyService.ResetMatch()
	lossStreaks[GameConfig.TeamAttackers] = 0
	lossStreaks[GameConfig.TeamDefenders] = 0

	for _, player in ipairs(Players:GetPlayers()) do
		EconomyService.SetCredits(player, GameConfig.StartingCredits)
	end
end

function EconomyService.AwardKill(killer: Player)
	EconomyService.AddCredits(killer, GameConfig.KillReward)
end

function EconomyService.AwardRoundEnd(winningTeamName: string, losingTeamName: string)
	lossStreaks[winningTeamName] = 0
	local currentLossStreak = (lossStreaks[losingTeamName] or 0) + 1
	lossStreaks[losingTeamName] = currentLossStreak

	local streakBonus = math.min((currentLossStreak - 1) * GameConfig.LossStreakStep, GameConfig.MaxLossStreakBonus)
	local loserPayout = GameConfig.LossRewardBase + streakBonus

	for _, player in ipairs(Players:GetPlayers()) do
		local team = player.Team
		if team then
			if team.Name == winningTeamName then
				EconomyService.AddCredits(player, GameConfig.WinReward)
			elseif team.Name == losingTeamName then
				EconomyService.AddCredits(player, loserPayout)
			end
		end
	end
end

local function handleBuyWeapon(player: Player, itemId: unknown)
	if typeof(itemId) ~= "string" then
		return
	end
	if not buyPhaseActive then
		return
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	local state = CombatService.GetPlayerState(player)
	if not state then
		return
	end

	local credits = EconomyService.GetCredits(player)

	-- Armor purchases
	if itemId == "LightArmor" then
		if state.Armor >= GameConfig.LightArmorMax then
			return
		end
		if credits < GameConfig.LightArmorCost then
			return
		end
		EconomyService.SetCredits(player, credits - GameConfig.LightArmorCost)
		CombatService.SetArmor(player, GameConfig.LightArmorMax)
		return
	elseif itemId == "HeavyArmor" then
		if state.Armor >= GameConfig.HeavyArmorMax then
			return
		end
		local effectiveCost = if state.Armor == GameConfig.LightArmorMax
			then (GameConfig.HeavyArmorCost - GameConfig.LightArmorCost)
			else GameConfig.HeavyArmorCost
		if credits < effectiveCost then
			return
		end
		EconomyService.SetCredits(player, credits - effectiveCost)
		CombatService.SetArmor(player, GameConfig.HeavyArmorMax)
		return
	end

	-- Weapon purchases: block duplicate buy if player has not dropped the current weapon in that slot
	local stats = WeaponConfig.Get(itemId)
	if not stats or stats.Cost <= 0 then
		return
	end
	if state.Loadout[stats.Slot] == stats.Id then
		return
	end
	if credits < stats.Cost then
		return
	end

	local granted = CombatService.GrantWeapon(player, stats.Id)
	if granted then
		EconomyService.SetCredits(player, credits - stats.Cost)
	end
end

local function onPlayerAdded(player: Player)
	playerCredits[player] = GameConfig.MaxCredits
	task.defer(function()
		EconomyService.SyncCredits(player)
	end)
end

local function onPlayerRemoving(player: Player)
	playerCredits[player] = nil
end

function EconomyService.Init()
	Remotes.BuyWeapon.OnServerEvent:Connect(handleBuyWeapon)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, existingPlayer in ipairs(Players:GetPlayers()) do
		onPlayerAdded(existingPlayer)
	end
end

return EconomyService
