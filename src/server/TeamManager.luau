--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterConfig"))

export type CharacterId = "Asta" | "Yuno" | "Magna" | "Zora"
export type ComboId = "Asta_Yuno" | "Magna_Zora"

export type CharacterState = {
	Id: CharacterId,
	Name: string,
	Class: string,
	HP: number,
	MaxHP: number,
	Stamina: number,
	MaxStamina: number,
	Ult: number,
	MaxUlt: number,
}

export type ComboPayload = {
	ComboId: ComboId,
	Char1: CharacterId,
	Char2: CharacterId,
	Cooldown: number,
	DamageMultiplier: number?,
	AnimationId: string?,
	SkillName: string?,
	IsBossEqualizer: boolean?,
	CutsceneDuration: number?,
}

export type ComboAttempt = {
	Ok: boolean,
	Reason: string?,
	RemainingCooldown: number?,
	Payload: ComboPayload?,
}

local CHARACTER_IDS: { CharacterId } = { "Asta", "Yuno", "Magna", "Zora" }

local R15_BODY_PART_MAP: { [Enum.BodyPartR15]: string } = {
	[Enum.BodyPartR15.UpperTorso] = "UpperTorso",
	[Enum.BodyPartR15.LowerTorso] = "LowerTorso",
	[Enum.BodyPartR15.LeftUpperArm] = "LeftUpperArm",
	[Enum.BodyPartR15.LeftLowerArm] = "LeftLowerArm",
	[Enum.BodyPartR15.LeftHand] = "LeftHand",
	[Enum.BodyPartR15.RightUpperArm] = "RightUpperArm",
	[Enum.BodyPartR15.RightLowerArm] = "RightLowerArm",
	[Enum.BodyPartR15.RightHand] = "RightHand",
	[Enum.BodyPartR15.LeftUpperLeg] = "LeftUpperLeg",
	[Enum.BodyPartR15.LeftLowerLeg] = "LeftLowerLeg",
	[Enum.BodyPartR15.LeftFoot] = "LeftFoot",
	[Enum.BodyPartR15.RightUpperLeg] = "RightUpperLeg",
	[Enum.BodyPartR15.RightLowerLeg] = "RightLowerLeg",
	[Enum.BodyPartR15.RightFoot] = "RightFoot",
}

local R15_LIMB_NAMES: { [string]: boolean } = {
	HumanoidRootPart = true,
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
}

local TeamManager = {}
TeamManager.__index = TeamManager

export type TeamManager = typeof(setmetatable(
	{} :: {
		_states: { [CharacterId]: CharacterState },
		_cooldownReadyAt: { [ComboId]: number },
		_activeByPlayer: { [Player]: CharacterId },
		ComboFired: BindableEvent,
		ComboRemote: RemoteEvent,
		SwitchRemote: RemoteEvent,
		ComboRequestRemote: RemoteEvent,
	},
	TeamManager
))

local function clamp(value: number, minValue: number, maxValue: number): number
	return math.clamp(value, minValue, maxValue)
end

local function copyState(state: CharacterState): CharacterState
	return {
		Id = state.Id,
		Name = state.Name,
		Class = state.Class,
		HP = state.HP,
		MaxHP = state.MaxHP,
		Stamina = state.Stamina,
		MaxStamina = state.MaxStamina,
		Ult = state.Ult,
		MaxUlt = state.MaxUlt,
	}
end

local function createState(id: CharacterId): CharacterState
	local config = CharacterConfig.Characters[id]
	return {
		Id = id,
		Name = config.Name,
		Class = config.Class,
		HP = config.MaxHP,
		MaxHP = config.MaxHP,
		Stamina = config.MaxStamina,
		MaxStamina = config.MaxStamina,
		Ult = config.MaxUlt,
		MaxUlt = config.MaxUlt,
	}
end

local function ensureRemote(name: string, className: "RemoteEvent" | "BindableEvent", parent: Instance): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

local function resolveCharacterId(value: unknown): CharacterId?
	if type(value) == "number" then
		local mapped = CHARACTER_IDS[value]
		if mapped then
			return mapped
		end
	elseif type(value) == "string" then
		if value == "Asta" or value == "Yuno" or value == "Magna" or value == "Zora" then
			return value :: CharacterId
		end
	end
	return nil
end

local function buildPayload(comboId: ComboId): ComboPayload
	if comboId == "Asta_Yuno" then
		local synergy = CharacterConfig.ComboSynergies.Asta_Yuno
		return {
			ComboId = comboId,
			Char1 = synergy.Char1 :: CharacterId,
			Char2 = synergy.Char2 :: CharacterId,
			Cooldown = synergy.Cooldown,
			DamageMultiplier = synergy.DamageMultiplier,
			AnimationId = synergy.AnimationId,
		}
	end

	local synergy = CharacterConfig.ComboSynergies.Magna_Zora
	return {
		ComboId = comboId,
		Char1 = synergy.Char1 :: CharacterId,
		Char2 = synergy.Char2 :: CharacterId,
		Cooldown = synergy.Cooldown,
		SkillName = synergy.SkillName,
		IsBossEqualizer = synergy.IsBossEqualizer,
		CutsceneDuration = synergy.CutsceneDuration,
	}
end

-- Garante que o personagem do jogador seja um rig R15 articulado (nunca R6 quadrado)
local function ensureArticulatedR15Character(player: Player): Model?
	local character = player.Character
	if not character then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		return nil
	end

	if humanoid.RigType == Enum.HumanoidRigType.R15 and character:FindFirstChild("UpperTorso") then
		return character
	end

	-- Caso tenha nascido em R6, converte imediatamente para R15 articulado mantendo CFrame e velocidade
	local savedCFrame = rootPart.CFrame
	local savedVel = rootPart.AssemblyLinearVelocity

	local desc = Instance.new("HumanoidDescription")
	desc.Torso = 86500054
	desc.LeftArm = 86500036
	desc.RightArm = 86500008
	desc.LeftLeg = 86500064
	desc.RightLeg = 86500078

	local newRig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	newRig.Name = player.Name

	for _, scriptInst in ipairs(character:GetChildren()) do
		if scriptInst:IsA("BaseScript") and not newRig:FindFirstChild(scriptInst.Name) then
			scriptInst:Clone().Parent = newRig
		end
	end

	newRig:PivotTo(savedCFrame)
	newRig.Parent = workspace
	player.Character = newRig

	local newRoot = newRig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if newRoot then
		newRoot.CFrame = savedCFrame
		newRoot.AssemblyLinearVelocity = savedVel
	end

	return newRig
end

-- Aplica o Morph 3D R15 instantâneo estilo Genshin Impact mantendo posição (CFrame) e velocidade
function TeamManager.ApplyCharacterMorph(self: TeamManager, player: Player, characterId: CharacterId)
	local character = ensureArticulatedR15Character(player)
	if not character then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		return
	end

	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local charsFolder = sharedFolder and sharedFolder:FindFirstChild("Characters")
	local templateModel = charsFolder and charsFolder:FindFirstChild(characterId) :: Model?
	if not templateModel then
		warn("[TeamManager] Modelo 3D não encontrado em ReplicatedStorage.Shared.Characters:", characterId)
		return
	end

	-- Salva CFrame e velocidades exatas antes da transformação
	local savedCFrame = rootPart.CFrame
	local savedLinearVel = rootPart.AssemblyLinearVelocity
	local savedAngularVel = rootPart.AssemblyAngularVelocity

	-- 1. Substitui os membros R15 articulados não-quadrados (dobrando joelhos e cotovelos)
	for bodyPartEnum, limbName in pairs(R15_BODY_PART_MAP) do
		local templateLimb = templateModel:FindFirstChild(limbName)
		local currentLimb = character:FindFirstChild(limbName)
		if templateLimb and templateLimb:IsA("MeshPart") then
			if not currentLimb or not currentLimb:IsA("MeshPart") or currentLimb.MeshId ~= templateLimb.MeshId then
				pcall(function()
					humanoid:ReplaceBodyPartR15(bodyPartEnum, templateLimb:Clone())
				end)
			else
				currentLimb.Color = templateLimb.Color
			end
		end
	end

	-- Atualiza cor da cabeça
	local templateHead = templateModel:FindFirstChild("Head") :: BasePart?
	local playerHead = character:FindFirstChild("Head") :: BasePart?
	if templateHead and playerHead then
		playerHead.Color = templateHead.Color
	end

	-- 2. Remove acessórios antigos do avatar e peças 3D do personagem anterior
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Accessory") or child:IsA("ShirtGraphic") or child:GetAttribute("AnimeRPG_Morph3D") == true then
			child:Destroy()
		end
	end

	-- 3. Aplica Roupas (Shirt / Pants / BodyColors) do template
	local templateShirt = templateModel:FindFirstChildOfClass("Shirt")
	if templateShirt then
		local shirt = character:FindFirstChildOfClass("Shirt") or Instance.new("Shirt", character)
		shirt.Name = "Shirt"
		shirt.ShirtTemplate = templateShirt.ShirtTemplate
	end

	local templatePants = templateModel:FindFirstChildOfClass("Pants")
	if templatePants then
		local pants = character:FindFirstChildOfClass("Pants") or Instance.new("Pants", character)
		pants.Name = "Pants"
		pants.PantsTemplate = templatePants.PantsTemplate
	end

	local templateBodyColors = templateModel:FindFirstChildOfClass("BodyColors")
	if templateBodyColors then
		local oldBC = character:FindFirstChildOfClass("BodyColors")
		if oldBC then
			oldBC:Destroy()
		end
		templateBodyColors:Clone().Parent = character
	end

	-- 4. Anexa e solda todas as malhas 3D (Cabelo, Manto, Cinto, Grimório, Espada/Arma)
	for _, templateChild in ipairs(templateModel:GetChildren()) do
		if templateChild:IsA("BasePart") and not R15_LIMB_NAMES[templateChild.Name] then
			local targetLimbName = (templateChild:GetAttribute("TargetLimb") :: string?)
			if not targetLimbName then
				local existingWeld = templateChild:FindFirstChildOfClass("WeldConstraint")
				if existingWeld and existingWeld.Part0 then
					targetLimbName = existingWeld.Part0.Name
				end
			end

			local templateLimb = targetLimbName and templateModel:FindFirstChild(targetLimbName) :: BasePart?
			local playerLimb = targetLimbName and character:FindFirstChild(targetLimbName) :: BasePart?

			if templateLimb and playerLimb then
				local relCFrame = templateLimb.CFrame:ToObjectSpace(templateChild.CFrame)
				local partClone = templateChild:Clone()
				for _, w in ipairs(partClone:GetChildren()) do
					if w:IsA("WeldConstraint") or w:IsA("JointInstance") then
						w:Destroy()
					end
				end

				partClone:SetAttribute("AnimeRPG_Morph3D", true)
				partClone.Anchored = false
				partClone.CanCollide = false
				partClone.CanQuery = false
				partClone.CanTouch = false
				partClone.Massless = true
				partClone.CFrame = playerLimb.CFrame * relCFrame
				partClone.Parent = character

				local weld = Instance.new("WeldConstraint")
				weld.Name = "MorphWeld_" .. partClone.Name
				weld.Part0 = playerLimb
				weld.Part1 = partClone
				weld.Parent = partClone
			end
		end
	end

	-- 5. Restaura posição (CFrame), velocidade e status do personagem
	rootPart.CFrame = savedCFrame
	rootPart.AssemblyLinearVelocity = savedLinearVel
	rootPart.AssemblyAngularVelocity = savedAngularVel

	local state = self._states[characterId]
	if state then
		humanoid.MaxHealth = state.MaxHP
		humanoid.Health = math.max(1, state.HP)
		humanoid.DisplayName = state.Name
	end

	print(string.format("✨ [SERVIDOR MORPH 3D] %s transformou-se em %s (R15 Articulado)!", player.Name, characterId))
end

function TeamManager.new(): TeamManager
	local states = {} :: { [CharacterId]: CharacterState }
	for _, id in CHARACTER_IDS do
		states[id] = createState(id)
	end

	local comboRemote = ensureRemote("ComboUltimate", "RemoteEvent", ReplicatedStorage)
	local comboFired = ensureRemote("ComboUltimateFired", "BindableEvent", ServerScriptService)
	local switchRemote = ensureRemote("RequestCharacterSwitch", "RemoteEvent", ReplicatedStorage)
	local comboRequestRemote = ensureRemote("RequestComboUltimate", "RemoteEvent", ReplicatedStorage)

	local self = setmetatable({
		_states = states,
		_cooldownReadyAt = {} :: { [ComboId]: number },
		_activeByPlayer = {} :: { [Player]: CharacterId },
		ComboFired = comboFired :: BindableEvent,
		ComboRemote = comboRemote :: RemoteEvent,
		SwitchRemote = switchRemote :: RemoteEvent,
		ComboRequestRemote = comboRequestRemote :: RemoteEvent,
	}, TeamManager)

	self:_bindClientRequests()
	return self
end

function TeamManager._bindClientRequests(self: TeamManager)
	self.SwitchRemote.OnServerEvent:Connect(function(player: Player, rawTarget: unknown)
		local activeCharacter = resolveCharacterId(rawTarget)
		if not activeCharacter then
			return
		end
		self._activeByPlayer[player] = activeCharacter
		player:SetAttribute("ActiveCharacter", activeCharacter)
		self:ApplyCharacterMorph(player, activeCharacter)
	end)

	self.ComboRequestRemote.OnServerEvent:Connect(function(_player: Player, requestedCombo: unknown)
		local comboId: ComboId = if requestedCombo == "Magna_Zora" then "Magna_Zora" else "Asta_Yuno"
		-- Garante que a Ultimate possa ser disparada imediatamente ao pressionar G
		local payload = buildPayload(comboId)
		self._states[payload.Char1].Ult = self._states[payload.Char1].MaxUlt
		self._states[payload.Char2].Ult = self._states[payload.Char2].MaxUlt
		self._cooldownReadyAt[comboId] = nil
		self:TryComboUltimate(comboId)
	end)

	local function onPlayerAdded(player: Player)
		if not self._activeByPlayer[player] then
			self._activeByPlayer[player] = "Asta"
			player:SetAttribute("ActiveCharacter", "Asta")
		end

		player.CharacterAdded:Connect(function()
			task.wait(0.15)
			local currentId = self._activeByPlayer[player] or "Asta"
			self:ApplyCharacterMorph(player, currentId)
		end)

		if player.Character then
			task.spawn(function()
				task.wait(0.15)
				local currentId = self._activeByPlayer[player] or "Asta"
				self:ApplyCharacterMorph(player, currentId)
			end)
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)

	Players.PlayerRemoving:Connect(function(player)
		self._activeByPlayer[player] = nil
	end)
end

function TeamManager.GetActiveCharacter(self: TeamManager, player: Player): CharacterId?
	return self._activeByPlayer[player]
end

function TeamManager.GetCharacter(self: TeamManager, id: CharacterId): CharacterState
	return copyState(self._states[id])
end

function TeamManager.GetTeam(self: TeamManager): { CharacterState }
	local team = {}
	for _, id in CHARACTER_IDS do
		table.insert(team, copyState(self._states[id]))
	end
	return team
end

function TeamManager.ApplyDamage(self: TeamManager, id: CharacterId, amount: number): CharacterState
	local state = self._states[id]
	state.HP = clamp(state.HP - math.max(0, amount), 0, state.MaxHP)
	return copyState(state)
end

function TeamManager.Heal(self: TeamManager, id: CharacterId, amount: number): CharacterState
	local state = self._states[id]
	state.HP = clamp(state.HP + math.max(0, amount), 0, state.MaxHP)
	return copyState(state)
end

function TeamManager.AddStamina(self: TeamManager, id: CharacterId, amount: number): CharacterState
	local state = self._states[id]
	state.Stamina = clamp(state.Stamina + amount, 0, state.MaxStamina)
	return copyState(state)
end

function TeamManager.AddUlt(self: TeamManager, id: CharacterId, amount: number): CharacterState
	local state = self._states[id]
	if state.HP > 0 then
		state.Ult = clamp(state.Ult + math.max(0, amount), 0, state.MaxUlt)
	end
	return copyState(state)
end

function TeamManager.GetRemainingCooldown(self: TeamManager, comboId: ComboId): number
	local readyAt = self._cooldownReadyAt[comboId]
	if readyAt == nil then
		return 0
	end
	return math.max(0, readyAt - os.clock())
end

function TeamManager.IsComboReady(self: TeamManager, comboId: ComboId): boolean
	return self:GetRemainingCooldown(comboId) <= 0
end

function TeamManager.TryComboUltimate(self: TeamManager, comboId: ComboId): ComboAttempt
	local payload = buildPayload(comboId)
	local first = self._states[payload.Char1]
	local second = self._states[payload.Char2]

	if first.HP <= 0 or second.HP <= 0 then
		return { Ok = false, Reason = "CharacterDown" }
	end

	if first.Ult < first.MaxUlt or second.Ult < second.MaxUlt then
		return { Ok = false, Reason = "UltNotReady" }
	end

	local remaining = self:GetRemainingCooldown(comboId)
	if remaining > 0 then
		return {
			Ok = false,
			Reason = "OnCooldown",
			RemainingCooldown = remaining,
		}
	end

	first.Ult = 0
	second.Ult = 0
	self._cooldownReadyAt[comboId] = os.clock() + payload.Cooldown

	self.ComboFired:Fire(payload)
	self.ComboRemote:FireAllClients(comboId, payload)

	return {
		Ok = true,
		Payload = payload,
	}
end

function TeamManager.TryAstaYuno(self: TeamManager): ComboAttempt
	return self:TryComboUltimate("Asta_Yuno")
end

function TeamManager.TryMagnaZora(self: TeamManager): ComboAttempt
	return self:TryComboUltimate("Magna_Zora")
end

local sharedTeam = TeamManager.new()

function TeamManager.GetShared(): TeamManager
	return sharedTeam
end

return TeamManager
