--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local _Remotes = require(ReplicatedStorage.Shared.Remotes)
local CombatService = require(ServerScriptService.Systems.CombatService)
local EconomyService = require(ServerScriptService.Systems.EconomyService)
local MatchService = require(ServerScriptService.Systems.MatchService)

CombatService.Init()
EconomyService.Init()

CombatService.OnPlayerKilled(function(killer: Player)
	EconomyService.AwardKill(killer)
end)

MatchService.Init()

print("[Server] Tactical FPS Match, Economy & Combat Services initialized")
