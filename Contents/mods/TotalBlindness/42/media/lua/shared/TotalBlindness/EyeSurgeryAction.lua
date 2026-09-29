---The eye surgery timed action (Surgery): the surgeon operates on a blind patient. A global class in shared code,
---like vanilla's ISStitch, so a multiplayer server can rebuild it by name; the result is applied in complete(),
---which runs in single player and on the server. It stops if the patient moves away or the requirements stop
---being met.
require "TimedActions/ISBaseTimedAction"
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Surgery = require("TotalBlindness/Surgery")

TBEyeSurgeryAction = ISBaseTimedAction:derive("TBEyeSurgeryAction")

local DURATION = 3000 -- ticks: a major procedure (vanilla stitching takes a few hundred)
local CHECK_TICKS = 30 -- the requirements (inventory scans) are checked this often, not every tick

function TBEyeSurgeryAction:isValid()
    if self.patient == nil or self.patient:isDead() then
        return false
    end
    -- The patient must stay put (vanilla's ISHealthPanel.DidPatientMove is client-only).
    if self.patient:getX() ~= self.patientX or self.patient:getY() ~= self.patientY then
        return false
    end
    self.tbCheckTimer = (self.tbCheckTimer or CHECK_TICKS) + getGameTime():getMultiplier()
    if self.tbRequirementsMet == nil or self.tbCheckTimer >= CHECK_TICKS then
        self.tbCheckTimer = 0
        local facts = Surgery.facts(self.character, self.patient, BlindnessManager.isActive, not isServer())
        self.tbRequirementsMet = #Surgery.missing(facts) == 0
    end
    return self.tbRequirementsMet
end

function TBEyeSurgeryAction:waitToStart()
    self.character:faceThisObject(self.patient)
    return self.character:shouldBeTurning()
end

function TBEyeSurgeryAction:start()
    -- Treating someone else, as vanilla ISStitch:start does for another player.
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Mid")
    self.character:reportEvent("EventLootItem")
    self.character:faceThisObject(self.patient)
end

function TBEyeSurgeryAction:update()
    self.character:faceThisObject(self.patient)
end

function TBEyeSurgeryAction:stop()
    ISBaseTimedAction.stop(self)
end

function TBEyeSurgeryAction:perform()
    ISBaseTimedAction.perform(self)
end

---Checks everything again where the result is applied (the server in multiplayer does not rely on the client),
---except the patient's posture, which a server may not know.
function TBEyeSurgeryAction:complete()
    local missing = Surgery.missing(Surgery.facts(self.character, self.patient, BlindnessManager.isActive, false))
    if #missing == 0 then
        Surgery.operate(self.character, self.patient)
    else
        Log.warn("eye surgery refused: " .. table.concat(missing, ", "))
    end
    return true
end

function TBEyeSurgeryAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return DURATION
end

function TBEyeSurgeryAction:new(surgeon, patient)
    local o = ISBaseTimedAction.new(self, surgeon)
    o.patient = patient
    o.patientX = patient:getX()
    o.patientY = patient:getY()
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

return TBEyeSurgeryAction
