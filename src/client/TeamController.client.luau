--!strict
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
if not Shared then return end
local Modules = Shared:WaitForChild("Modules", 10)
if not Modules then return end

local CameraShaker = require(Modules:WaitForChild("CameraShaker"))

print("🟢 [CLIENTE ATIVO] Sistema de combate, Morph 3D R15 e Ultimate prontos!")

-- Configuração do Tremor de Câmera
local camShake = CameraShaker.new(Enum.RenderPriority.Camera.Value, function(shakeCFrame)
	local currentCam = workspace.CurrentCamera
	if currentCam then
		currentCam.CFrame = currentCam.CFrame * shakeCFrame
	end
end)
camShake:Start()

-- 1. Impact Frame da Ultimate (Saturation = -1 e Contrast = 3 por 0.18s)
local function TriggerImpactFrame()
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AnimeImpactFrame"
	cc.Saturation = -1
	cc.Contrast = 3
	cc.Parent = Lighting

	task.delay(0.18, function()
		local tween = TweenService:Create(cc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Saturation = 0,
			Contrast = 0,
		})
		tween:Play()
		tween.Completed:Connect(function()
			cc:Destroy()
		end)
	end)
end

-- 2. FOV Punch Agressivo da Ultimate (25 instantâneo -> 70 em 0.35s com EasingStyle.Back)
local function TriggerUltimateFOVPunch()
	local currentCam = workspace.CurrentCamera
	if not currentCam then return end

	currentCam.FieldOfView = 25
	local tween = TweenService:Create(currentCam, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		FieldOfView = 70,
	})
	tween:Play()
end

-- 3. Áudio Infalível da Ultimate dentro de workspace.CurrentCamera (Volume 6)
local function PlayUltimateSound()
	local currentCam = workspace.CurrentCamera
	if not currentCam then return end

	local sound = Instance.new("Sound")
	sound.Name = "UltimateExplosionSFX"
	sound.SoundId = "rbxassetid://9126102254"
	sound.Volume = 6
	sound.Parent = currentCam
	sound:Play()
	Debris:AddItem(sound, 6)
end

-- 4. Efeito de Troca de Personagem (1, 2, 3, 4): Som de corte/vento na câmera + FOV punch (70 -> 60 -> 70) + Flash rápido
local function TriggerCharacterSwitchFX()
	local currentCam = workspace.CurrentCamera
	if not currentCam then return end

	-- Áudio de corte/vento na câmera
	local switchSound = Instance.new("Sound")
	switchSound.Name = "CharacterSwitchSFX"
	switchSound.SoundId = "rbxassetid://9120769331"
	switchSound.Volume = 3.5
	switchSound.PlaybackSpeed = 1.15
	switchSound.Parent = currentCam
	switchSound:Play()
	Debris:AddItem(switchSound, 4)

	-- Leve FOV Punch (70 -> 60 -> 70)
	currentCam.FieldOfView = 60
	local fovTween = TweenService:Create(currentCam, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		FieldOfView = 70,
	})
	fovTween:Play()

	-- Flash rápido de transformação 3D
	local flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "SwitchFlashFX"
	flash.Brightness = 0.45
	flash.Contrast = 0.6
	flash.Parent = Lighting

	local flashTween = TweenService:Create(flash, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		Contrast = 0,
	})
	flashTween:Play()
	flashTween.Completed:Connect(function()
		flash:Destroy()
	end)

	camShake:Shake(CameraShaker.Presets.Bump)
end

-- Conexão com o Evento da Ultimate do Servidor
local comboEvent = ReplicatedStorage:WaitForChild("ComboUltimate", 10) :: RemoteEvent
if comboEvent then
	comboEvent.OnClientEvent:Connect(function(synergyKey, _payload)
		print("🔥 [ULTIMATE EXECUTADA NO CLIENTE]:", synergyKey)
		PlayUltimateSound()
		TriggerImpactFrame()
		TriggerUltimateFOVPunch()
		-- Tremor pesado Earthquake na potência máxima
		camShake:Shake(CameraShaker.Presets.Earthquake)
		camShake:ShakeOnce(12, 20, 0, 0.9)
	end)
end

-- Captura do Teclado (1, 2, 3, 4 para troca 3D; G para Ultimate)
local requestSwitch = ReplicatedStorage:WaitForChild("RequestCharacterSwitch", 10) :: RemoteEvent
local requestCombo = ReplicatedStorage:WaitForChild("RequestComboUltimate", 10) :: RemoteEvent

local SWITCH_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.KeypadOne] = 1,
	[Enum.KeyCode.KeypadTwo] = 2,
	[Enum.KeyCode.KeypadThree] = 3,
	[Enum.KeyCode.KeypadFour] = 4,
}

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	local slotIndex = SWITCH_KEYS[input.KeyCode]
	if slotIndex ~= nil then
		TriggerCharacterSwitchFX()
		if requestSwitch then
			requestSwitch:FireServer(slotIndex)
		end
		return
	end

	if input.KeyCode == Enum.KeyCode.G then
		print("🟡 [TECLADO] Pedindo Ultimate Combinada...")
		if requestCombo then
			requestCombo:FireServer("Asta_Yuno")
		end
	end
end)
