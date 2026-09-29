---The Echolocation skill (media/perks.txt; spec v2 §11–15, §67): XP from pulses, and the range it buys.
---It is a native perk (Perks.Echolocation), so levels, XP and saving work like any other skill.
local Settings = require("TotalBlindness/Settings")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Log = require("TotalBlindness/Log")

local EcholocationSkill = {}

local reportedMissing = false

---@return PerkFactory.Perk|nil nil when media/perks.txt was not loaded
function EcholocationSkill.perk()
    local perk = Perks and Perks.Echolocation
    if perk == nil and not reportedMissing then
        reportedMissing = true
        Log.warn("Perks.Echolocation is missing (media/perks.txt not loaded?); echolocation stays at level 0")
    end
    return perk
end

---@param player IsoPlayer
---@return integer 0..10
function EcholocationSkill.level(player)
    local perk = EcholocationSkill.perk()
    if perk == nil then
        return 0
    end
    return player:getPerkLevel(perk)
end

---Pure: range in tiles at a skill level. curve 1 grows evenly, above 1 slowly at first.
---@return number
function EcholocationSkill.rangeForLevel(level, base, max, curve)
    local t = math.max(0, math.min(10, level)) / 10
    return base + (max - base) * (t ^ curve)
end

---@param player IsoPlayer
---@return number tiles a pulse reaches, including hearing traits
function EcholocationSkill.range(player)
    return EcholocationSkill.rangeForLevel(EcholocationSkill.level(player), Settings.get("EchoRangeBase"),
        Settings.get("EchoRangeMax"), Settings.get("EchoRangeCurve")) * BlindnessManager.hearingMultiplier(player)
end

---Pure: XP for one pulse. It does not depend on what the pulse found, so dense areas give no bonus
---(spec §15); automatic pulses get the configured penalty (§17).
---@return number
function EcholocationSkill.xpForPulse(automatic, manualXP, autoMultiplier)
    if automatic then
        return manualXP * autoMultiplier
    end
    return manualXP
end

EcholocationSkill.COMMAND_MODULE = "TotalBlindness"
EcholocationSkill.COMMAND_XP = "echoXP"

---Grants a pulse's XP where XP is authoritative. In single player that is here (the global addXp adds it
---directly). A multiplayer client asks the server (server/TotalBlindness/EchoServer.lua), which grants it with
---the same global and sends it back: on a client addXp does nothing and getXp():AddXP would change only the
---client's copy (docs/game-api.md §8).
---@param player IsoPlayer
---@param automatic boolean
function EcholocationSkill.award(player, automatic)
    if isClient() then
        sendClientCommand(player, EcholocationSkill.COMMAND_MODULE, EcholocationSkill.COMMAND_XP,
            { automatic = automatic == true })
        return
    end
    EcholocationSkill.grant(player, automatic)
end

---Adds a pulse's XP (single player, or the server answering a client).
function EcholocationSkill.grant(player, automatic)
    local perk = EcholocationSkill.perk()
    if perk == nil then
        return
    end
    local xp = EcholocationSkill.xpForPulse(automatic, Settings.get("EchoXPManual"), Settings.get("EchoXPAutoMultiplier"))
    if xp > 0 then
        addXp(player, perk, xp)
    end
end

return EcholocationSkill
