--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteMap = {
	FireWeapon: RemoteEvent,
	ReloadWeapon: RemoteEvent,
	SwitchSlot: RemoteEvent,
	BuyWeapon: RemoteEvent,
	DropWeapon: RemoteEvent,
	StateSync: RemoteEvent,
	RoundStateChanged: RemoteEvent,
	HitConfirmed: RemoteEvent,
	ReplicateShot: RemoteEvent,
	KillFeed: RemoteEvent,
}

local REMOTE_NAMES: { string } = {
	"FireWeapon",
	"ReloadWeapon",
	"SwitchSlot",
	"BuyWeapon",
	"DropWeapon",
	"StateSync",
	"RoundStateChanged",
	"HitConfirmed",
	"ReplicateShot",
	"KillFeed",
}

local remotesFolder: Folder

if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		remotesFolder = existing
	else
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
		remotesFolder = folder
	end

	for _, remoteName in ipairs(REMOTE_NAMES) do
		if not remotesFolder:FindFirstChild(remoteName) then
			local event = Instance.new("RemoteEvent")
			event.Name = remoteName
			event.Parent = remotesFolder
		end
	end
else
	remotesFolder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local remotes: { [string]: RemoteEvent } = {}
for _, remoteName in ipairs(REMOTE_NAMES) do
	local inst = remotesFolder:WaitForChild(remoteName)
	remotes[remoteName] = inst :: RemoteEvent
end

return (remotes :: any) :: RemoteMap
