--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

-- Força configuração R15 articulada no StarterPlayer
StarterPlayer.LoadCharacterAppearance = true

local REMOTE_NAMES = { "RequestCharacterSwitch", "RequestComboUltimate", "ComboUltimate" }

for _, name in REMOTE_NAMES do
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		continue
	end
	if existing then
		existing:Destroy()
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = ReplicatedStorage
end

local TeamManager = require(script.Parent.TeamManager)

TeamManager.GetShared()
print("🟢 [SERVIDOR ATIVO] Sistema R15 3D Morph (Asta, Yuno, Magna, Zora) e Combo Ultimate prontos!")
