--!strict
local Players = game:GetService("Players")

local localPlayer = Players.LocalPlayer
localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson

local MovementController = require(script.Parent.MovementController)
local CameraController = require(script.Parent.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local HUDController = require(script.Parent.HUDController)

MovementController.Init()
CameraController.Init()
ViewmodelController.Init()
WeaponController.Init()
HUDController.Init()

print("[Client] Tactical FPS Full Stack Initialized")
