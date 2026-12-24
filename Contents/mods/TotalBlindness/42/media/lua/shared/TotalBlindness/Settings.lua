---Server/world settings (media/sandbox-options.txt, spec v2 §19, §69), read as SandboxVars.TotalBlindness.
---The same defaults apply when the sandbox table is not ready (main menu, unit tests).
---Per-player preferences (key, automatic mode, picture) live in client/TotalBlindness/PlayerOptions.lua.
local Settings = {}

-- Keep in sync with media/sandbox-options.txt (tools/validate.py checks names and defaults).
Settings.DEFAULTS = {
    EchoRangeBase = 4,
    EchoRangeMax = 16,
    EchoRangeCurve = 1,
    EchoXPManual = 1,
    EchoXPAutoMultiplier = 0.001,
    EchoClickCooldown = 0.8,
    EchoAutoMinInterval = 0.5,
    EchoWaveSpeed = 18,
    EchoHoldSeconds = 1.5,
    EchoFadeSeconds = 1.5,
    EchoNoiseRadius = 8,
    EchoNoiseSpread = 0.5,
    EchoEngineRadius = 4,
    FreezeMovingEntities = true,
    MemoryLearningRate = 1,
    MemoryDecayPerDay = 0,
    BrailleBookRatio = 0.5,
    ReadAloud = true,
    ReadAloudRadius = 3,
    ReadAloudMaxListeners = 4,
    ReadAloudPageShare = 1,
    SerumSuccessChance = 0.25,
    SerumGuaranteedAfter = 2,
    SerumCount = 2,
    SerumChanceSecure = 0.3,
    SerumChancePharmacy = 0.02,
    SurgerySuccessChance = 0.25,
    SurgeryMinLevel = 10,
    EyeInjuries = true,
    EyeInjuryPvP = true,
    EyeChanceZombie = 0.1,
    EyeChanceBlade = 0.25,
    EyeChanceFall = 0.1,
    EyeChanceCar = 0.1,
    EyeChancePoison = 0.2,
    EyeChanceBoth = 0.1,
    EyeInfectionChance = 0.5,
    EyeInfectionDays = 3,
    EyeProtectionClosed = 0.8,
    EyeProtectionGlasses = 0.25,
    EyeTransplants = true,
    TransplantSuccessChance = 0.25,
}

---@param name string option name as in media/sandbox-options.txt
function Settings.get(name)
    local vars = SandboxVars and SandboxVars.TotalBlindness
    local value = vars and vars[name]
    if value == nil then
        return Settings.DEFAULTS[name]
    end
    return value
end

return Settings
