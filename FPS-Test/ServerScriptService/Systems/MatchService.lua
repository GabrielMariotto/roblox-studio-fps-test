--!strict
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local CombatService = require(ServerScriptService.Systems.CombatService)
local EconomyService = require(ServerScriptService.Systems.EconomyService)

export type MatchPhase = "Waiting" | "BuyPhase" | "Combat" | "RoundEnd" | "MatchEnd"

local MatchService = {}

local attackersTeam: Team
local defendersTeam: Team

local currentPhase: MatchPhase = "Waiting"
local timeRemaining = 0
local roundNumber = 0
local scores = {
	Attackers = 0,
	Defenders = 0,
}

local function ensureTeams()
	local existingAtk = Teams:FindFirstChild(GameConfig.TeamAttackers)
	if existingAtk and existingAtk:IsA("Team") then
		attackersTeam = existingAtk
	else
		local atk = Instance.new("Team")
		atk.Name = GameConfig.TeamAttackers
		atk.TeamColor = GameConfig.AttackerTeamColor
		atk.AutoAssignable = false
		atk.Parent = Teams
		attackersTeam = atk
	end

	local existingDef = Teams:FindFirstChild(GameConfig.TeamDefenders)
	if existingDef and existingDef:IsA("Team") then
		defendersTeam = existingDef
	else
		local def = Instance.new("Team")
		def.Name = GameConfig.TeamDefenders
		def.TeamColor = GameConfig.DefenderTeamColor
		def.AutoAssignable = false
		def.Parent = Teams
		defendersTeam = def
	end
end

local function ensureDefaultSpawns()
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("SpawnLocation") and not desc.Neutral then
			return
		end
	end

	local existingFolder = workspace:FindFirstChild("DefaultTacticalSpawns")
	if existingFolder then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "DefaultTacticalSpawns"
	folder.Parent = workspace

	for i = 1, 5 do
		local offsetZ = (i - 3) * 8

		local atkSpawn = Instance.new("SpawnLocation")
		atkSpawn.Name = "AttackerSpawn_" .. tostring(i)
		atkSpawn.Size = Vector3.new(6, 1, 6)
		atkSpawn.Position = Vector3.new(-65, 1, offsetZ)
		atkSpawn.Anchored = true
		atkSpawn.Neutral = false
		atkSpawn.TeamColor = GameConfig.AttackerTeamColor
		atkSpawn.BrickColor = GameConfig.AttackerTeamColor
		atkSpawn.Material = Enum.Material.SmoothPlastic
		atkSpawn.Duration = 0
		atkSpawn.Parent = folder

		local defSpawn = Instance.new("SpawnLocation")
		defSpawn.Name = "DefenderSpawn_" .. tostring(i)
		defSpawn.Size = Vector3.new(6, 1, 6)
		defSpawn.Position = Vector3.new(65, 1, offsetZ)
		defSpawn.Anchored = true
		defSpawn.Neutral = false
		defSpawn.TeamColor = GameConfig.DefenderTeamColor
		defSpawn.BrickColor = GameConfig.DefenderTeamColor
		defSpawn.Material = Enum.Material.SmoothPlastic
		defSpawn.Duration = 0
		defSpawn.Parent = folder
	end
end

local function assignBalancedTeam(player: Player)
	local atkCount = #attackersTeam:GetPlayers()
	local defCount = #defendersTeam:GetPlayers()
	if atkCount <= defCount then
		player.Team = attackersTeam
	else
		player.Team = defendersTeam
	end
end

local function broadcastRoundState(bannerText: string?)
	Remotes.RoundStateChanged:FireAllClients(currentPhase, timeRemaining, {
		Attackers = scores.Attackers,
		Defenders = scores.Defenders,
		Round = roundNumber,
		Banner = bannerText or "",
	})
end

local function isPlayerAlive(player: Player): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return character ~= nil and humanoid ~= nil and humanoid.Health > 0
end

local function countAliveOnTeam(team: Team): number
	local alive = 0
	for _, player in ipairs(team:GetPlayers()) do
		if isPlayerAlive(player) then
			alive += 1
		end
	end
	return alive
end

local function respawnAllPlayers(freshReset: boolean)
	CombatService.ClearDroppedWeapons()

	for _, player in ipairs(Players:GetPlayers()) do
		if not player.Team then
			assignBalancedTeam(player)
		end

		local survivedPrevious = (not freshReset) and isPlayerAlive(player)
		CombatService.ResetPlayerForRound(player, survivedPrevious)
		player:LoadCharacter()
		EconomyService.SyncCredits(player)
	end
end

local function runCountdown(seconds: number, earlyBreakCheck: (() -> boolean)?)
	timeRemaining = seconds
	while timeRemaining > 0 do
		broadcastRoundState()
		task.wait(1)
		timeRemaining -= 1
		if earlyBreakCheck and earlyBreakCheck() then
			break
		end
	end
end

local function bindPlayerWarmupRespawn(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			if currentPhase == "Waiting" then
				task.delay(2, function()
					if player.Parent and currentPhase == "Waiting" then
						CombatService.ResetPlayerForRound(player, false)
						player:LoadCharacter()
					end
				end)
			end
		end)
	end)
end

local function runMatchLoop()
	while true do
		if #Players:GetPlayers() < GameConfig.MinPlayersToStart then
			currentPhase = "Waiting"
			timeRemaining = 0
			roundNumber = 0
			scores.Attackers = 0
			scores.Defenders = 0
			CombatService.SetCombatEnabled(true)
			EconomyService.SetBuyPhaseActive(true)
			broadcastRoundState("WARMUP - [B] SHOP  |  [G] DROP WEAPON")
			task.wait(GameConfig.WaitingCheckInterval)
			continue
		end

		roundNumber = 0
		scores.Attackers = 0
		scores.Defenders = 0
		EconomyService.ResetMatch()

		while scores.Attackers < GameConfig.RoundsToWin
			and scores.Defenders < GameConfig.RoundsToWin
			and #Players:GetPlayers() >= GameConfig.MinPlayersToStart
		do
			roundNumber += 1
			local isFirstRound = roundNumber == 1

			currentPhase = "BuyPhase"
			CombatService.SetCombatEnabled(false)
			EconomyService.SetBuyPhaseActive(true)
			respawnAllPlayers(isFirstRound)
			broadcastRoundState("BUY PHASE - [B] SHOP  |  [G] DROP WEAPON")
			runCountdown(GameConfig.BuyPhaseDuration, nil)

			if #Players:GetPlayers() < GameConfig.MinPlayersToStart then
				break
			end

			currentPhase = "Combat"
			CombatService.SetCombatEnabled(true)
			EconomyService.SetBuyPhaseActive(false)
			broadcastRoundState("COMBAT")

			local roundWinner: string? = nil
			runCountdown(GameConfig.CombatPhaseDuration, function()
				local atkAlive = countAliveOnTeam(attackersTeam)
				local defAlive = countAliveOnTeam(defendersTeam)

				if atkAlive == 0 and defAlive > 0 then
					roundWinner = GameConfig.TeamDefenders
					return true
				elseif defAlive == 0 and atkAlive > 0 then
					roundWinner = GameConfig.TeamAttackers
					return true
				elseif atkAlive == 0 and defAlive == 0 then
					roundWinner = GameConfig.TeamDefenders
					return true
				end
				return false
			end)

			local winner = roundWinner or GameConfig.TeamDefenders
			local loser = if winner == GameConfig.TeamAttackers then GameConfig.TeamDefenders else GameConfig.TeamAttackers

			if winner == GameConfig.TeamAttackers then
				scores.Attackers += 1
			else
				scores.Defenders += 1
			end

			currentPhase = "RoundEnd"
			CombatService.SetCombatEnabled(false)
			EconomyService.SetBuyPhaseActive(false)
			EconomyService.AwardRoundEnd(winner, loser)
			broadcastRoundState(string.upper(winner) .. " WIN THE ROUND")
			runCountdown(GameConfig.RoundEndDuration, nil)
		end

		if scores.Attackers >= GameConfig.RoundsToWin or scores.Defenders >= GameConfig.RoundsToWin then
			currentPhase = "MatchEnd"
			CombatService.SetCombatEnabled(false)
			EconomyService.SetBuyPhaseActive(false)
			local champion = if scores.Attackers >= GameConfig.RoundsToWin then "ATTACKERS" else "DEFENDERS"
			broadcastRoundState(champion .. " WIN THE MATCH!")
			runCountdown(GameConfig.MatchEndDuration, nil)
		end
	end
end

function MatchService.Init()
	Players.CharacterAutoLoads = false
	ensureTeams()
	ensureDefaultSpawns()

	Players.PlayerAdded:Connect(function(player: Player)
		bindPlayerWarmupRespawn(player)
		assignBalancedTeam(player)
		CombatService.ResetPlayerForRound(player, false)
		player:LoadCharacter()
		task.defer(function()
			EconomyService.SetCredits(player, GameConfig.MaxCredits)
			broadcastRoundState()
		end)
	end)

	for _, existing in ipairs(Players:GetPlayers()) do
		bindPlayerWarmupRespawn(existing)
		assignBalancedTeam(existing)
		CombatService.ResetPlayerForRound(existing, false)
		existing:LoadCharacter()
	end

	task.spawn(runMatchLoop)
end

return MatchService
