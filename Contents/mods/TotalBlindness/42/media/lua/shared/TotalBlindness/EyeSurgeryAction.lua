---The eye surgery timed action (Surgery): the surgeon operates on a blind patient. A global class in shared code,
---like vanilla's ISStitch, so a multiplayer server can rebuild it by name; the result is applied in complete(),
---which runs in single player and on the server. It stops if the patient moves away or the requirements stop
---being met.
require "TimedActions/ISBaseTimedAction"
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Surgery = require("TotalBlindness/Surgery")

TBEyeSurgeryAction = ISBaseTimedAction:derive("TBEyeSurgeryAction")

local DURATION = 3000 -- ticks: a major procedure (vanilla stitching takes a few hundred)

function TBEyeSurgeryAction:isValid()
    if self.patient == nil or self.patient:isDead() then
        return false
    end
    -- The patient must stay put (vanilla's ISHealthPanel.DidPatientMove is client-only; this also runs on servers).
    if self.patient:getX() ~= self.patientX or self.patient:getY() ~= self.patientY then
        return false
    end
    return #Surgery.missing(Surgery.facts(self.character, self.patient, BlindnessManager.isActive)) == 0
end

function TBEyeSurgeryAction:waitToStart()
    self.character:faceThisObject(self.patient)
    return self.character:shouldBeTurning()
end

function TBEyeSurgeryAction:start()
    self:setActionAnim(CharacterActionAnims.Bandage)
    self:setAnimVariable("BandageType", "Head") -- the eyes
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

function TBEyeSurgeryAction:complete()
    Surgery.operate(self.character, self.patient)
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
