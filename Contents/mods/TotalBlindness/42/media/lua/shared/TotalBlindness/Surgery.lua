---Eye surgery (spec v2 §54–58): another player with First Aid (vanilla's "Doctor" perk, the spec's "Medicine")
---at SurgeryMinLevel (10) can operate on a blind player. It needs the right place (a hospital room, a medical
---room or a laboratory), the patient seated or lying close by, and tools: a scalpel, tweezers, a suture needle
---(used up) and a disinfectant or alcohol wipes (a wipe is used up). It is a long procedure (TBEyeSurgeryAction)
---and succeeds with SurgerySuccessChance (25 %); success restores normal sight (§56), failure changes
---nothing but the used supplies. The result is applied in the action's complete(): by the server in
---multiplayer, which syncs the patient's traits.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")
local Lang = require("TotalBlindness/Lang")

local Surgery = {}

Surgery.ROOMS = {
    hospitalroom = true,
    medical = true,
    medicaloffice = true,
    laboratory = true,
}

-- Tools: each entry is one requirement, met by any of its items. `used` items are consumed by the operation.
Surgery.TOOLS = {
    { key = "UI_TotalBlindness_Surgery_Scalpel", items = { "Base.Scalpel" } },
    { key = "UI_TotalBlindness_Surgery_Tweezers", items = { "Base.Tweezers" } },
    { key = "UI_TotalBlindness_Surgery_SutureNeedle", items = { "Base.SutureNeedle" }, used = true },
    { key = "UI_TotalBlindness_Surgery_Disinfectant", items = { "Base.AlcoholWipes", "Base.Disinfectant" }, usedFirst = true },
}

Surgery.MAX_DISTANCE = 2 -- tiles between surgeon and patient

---Pure: what is missing, as translation keys (empty when the surgery can start).
---facts: { surgeonLevel, minLevel, patientBlind, samePerson, roomOk, patientSettled, distance, tools = { [key] = true } }
---@return table keys
function Surgery.missing(facts)
    local missing = {}
    if facts.samePerson then
        missing[#missing + 1] = "UI_TotalBlindness_Surgery_NotYourself"
        return missing
    end
    if not facts.patientBlind then
        missing[#missing + 1] = "UI_TotalBlindness_Surgery_NotBlind"
    end
    if facts.surgeonLevel < facts.minLevel then
        missing[#missing + 1] = "UI_TotalBlindness_Surgery_Skill"
    end
    if not facts.roomOk then
        missing[#missing + 1] = "UI_TotalBlindness_Surgery_Room"
    end
    if not facts.patientSettled or facts.distance > Surgery.MAX_DISTANCE then
        missing[#missing + 1] = "UI_TotalBlindness_Surgery_Patient"
    end
    for i = 1, #Surgery.TOOLS do
        local tool = Surgery.TOOLS[i]
        if not facts.tools[tool.key] then
            missing[#missing + 1] = tool.key
        end
    end
    return missing
end

---Pure: whether the operation works.
function Surgery.succeeds(chance, roll)
    return roll < chance
end

---@return boolean whether the square is in a room fit for surgery
function Surgery.roomOk(square)
    local room = square and square:getRoom()
    local def = room and room:getRoomDef()
    local name = def and def:getName()
    return name ~= nil and Surgery.ROOMS[string.lower(name)] == true
end

---@return InventoryItem|nil the first item of a tool requirement the surgeon carries
function Surgery.findTool(inventory, tool)
    for i = 1, #tool.items do
        local item = inventory:getFirstTypeRecurse(tool.items[i])
        if item ~= nil then
            return item
        end
    end
    return nil
end

---Everything Surgery.missing needs, read from the game. withPosture = false skips the patient's posture (seated
---or lying), which a server may not know for a remote player; everything else is checked everywhere.
function Surgery.facts(surgeon, patient, isBlind, withPosture)
    local inventory = surgeon:getInventory()
    local tools = {}
    for i = 1, #Surgery.TOOLS do
        tools[Surgery.TOOLS[i].key] = Surgery.findTool(inventory, Surgery.TOOLS[i]) ~= nil
    end
    local dx, dy = patient:getX() - surgeon:getX(), patient:getY() - surgeon:getY()
    return {
        samePerson = surgeon == patient,
        patientBlind = isBlind(patient),
        surgeonLevel = surgeon:getPerkLevel(Perks.Doctor),
        minLevel = Settings.get("SurgeryMinLevel"),
        roomOk = Surgery.roomOk(patient:getCurrentSquare()) and Surgery.roomOk(surgeon:getCurrentSquare()),
        patientSettled = withPosture == false or patient:isSitOnGround() or patient:isSittingOnFurniture()
            or patient:isAsleep(),
        distance = math.sqrt(dx * dx + dy * dy),
        tools = tools,
    }
end

---Uses the supplies and applies the result. Runs where the game applies action results (single player, or
---the server in multiplayer).
---@return boolean cured
function Surgery.operate(surgeon, patient)
    local inventory = surgeon:getInventory()
    for i = 1, #Surgery.TOOLS do
        local tool = Surgery.TOOLS[i]
        if tool.used or tool.usedFirst then
            local item = inventory:getFirstTypeRecurse(tool.items[1])
            if item ~= nil then
                -- One use: the needle, or one wipe of a pack (AlcoholWipes is drainable); a disinfectant bottle is
                -- kept. As vanilla ISStitch:complete does.
                item:UseAndSync()
            end
        end
    end
    local chance = Settings.get("SurgerySuccessChance")
    local cured = Surgery.succeeds(chance, ZombRandFloat(0, 1))
    if cured then
        local blindness = Registries.getTotalBlindnessTrait()
        if blindness ~= nil then
            patient:getCharacterTraits():remove(blindness)
        end
        sendSyncPlayerFields(patient, 0x00000002) -- PF_Traits (vanilla ISReadABook.lua:372)
        HaloTextHelper.addGoodText(patient, Lang.text("IGUI_TotalBlindness_SurgeryWorked"))
        HaloTextHelper.addGoodText(surgeon, Lang.text("IGUI_TotalBlindness_SurgeryWorkedSurgeon"))
    else
        HaloTextHelper.addBadText(patient, Lang.text("IGUI_TotalBlindness_SurgeryFailed"))
        HaloTextHelper.addBadText(surgeon, Lang.text("IGUI_TotalBlindness_SurgeryFailed"))
    end
    Log.info("eye surgery by " .. tostring(surgeon:getUsername()) .. " on " .. tostring(patient:getUsername()) .. ": "
        .. (cured and "sight restored" or "no effect") .. " (chance " .. tostring(chance) .. ")")
    return cured
end

return Surgery
