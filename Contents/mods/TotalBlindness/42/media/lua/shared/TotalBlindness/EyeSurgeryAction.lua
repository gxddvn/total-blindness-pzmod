---The eye surgery timed action: the surgeon operates on a blind patient (Surgery), or puts a new eye in when a side
---is given (Transplant). A global class in shared code, like vanilla's ISStitch, so a multiplayer server can rebuild
---it by name: it sends the fields named as new()'s parameters (NetTimedAction.set [bytecode]), so the two must match.
---The result is applied in complete(), which runs in single player and on the server. It stops if the patient moves away or the requirements stop
---being met.
require "TimedActions/ISBaseTimedAction"
local Log = require("TotalBlindness/Log")
local Eyes = require("TotalBlindness/Eyes")
local Surgery = require("TotalBlindness/Surgery")
local Transplant = require("TotalBlindness/Transplant")

TBEyeSurgeryAction = ISBaseTimedAction:derive("TBEyeSurgeryAction")

local DURATION = 3000 -- ticks: a major procedure (vanilla stitching takes a few hundred)
local CHECK_TICKS = 30 -- the requirements (inventory scans) are checked this often, not every tick

-- What is missing for the operation, as translation keys.
local function missingFor(action, withPosture)
    if action.side ~= nil then
        return Surgery.missing(Transplant.facts(action.character, action.patient, action.side, withPosture))
    end
    return Surgery.missing(Surgery.facts(action.character, action.patient, Eyes.anyBlind, withPosture))
end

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
        self.tbRequirementsMet = #missingFor(self, not isServer()) == 0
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
    local missing = missingFor(self, false)
    if #missing > 0 then
        Log.warn("eye surgery refused: " .. table.concat(missing, ", "))
    elseif self.side ~= nil then
        Transplant.operate(self.character, self.patient, self.side)
    else
        Surgery.operate(self.character, self.patient)
    end
    return true
end

function TBEyeSurgeryAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return DURATION
end

---@param side string|nil the socket a new eye goes into (Eyes.LEFT or Eyes.RIGHT); nil: surgery on blind eyes
function TBEyeSurgeryAction:new(character, patient, side)
    local o = ISBaseTimedAction.new(self, character)
    o.patient = patient
    o.side = side
    o.patientX = patient:getX()
    o.patientY = patient:getY()
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

return TBEyeSurgeryAction
