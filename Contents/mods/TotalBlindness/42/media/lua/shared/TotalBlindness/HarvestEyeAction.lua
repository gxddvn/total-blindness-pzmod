---Cutting an eye out of a zombie's body (Transplant). A global class in shared code, like the eye surgery's, so a
---multiplayer server can rebuild it by name (its parameters are named as its fields for that); the result is applied
---in complete(), which runs in single player and on the server.
require "TimedActions/ISBaseTimedAction"
local Transplant = require("TotalBlindness/Transplant")

TBHarvestEyeAction = ISBaseTimedAction:derive("TBHarvestEyeAction")

local DURATION = 400 -- ticks

function TBHarvestEyeAction:isValid()
    if self.body == nil or self.body:getStaticMovingObjectIndex() < 0 then
        return false -- taken away, or it got up
    end
    return Transplant.enabled() and #Transplant.missingForHarvest(Transplant.harvestFacts(self.character, self.body)) == 0
end

function TBHarvestEyeAction:waitToStart()
    self.character:faceThisObject(self.body)
    return self.character:shouldBeTurning()
end

function TBHarvestEyeAction:start()
    self:setActionAnim("Loot")
    self:setAnimVariable("LootPosition", "Low")
    self.character:reportEvent("EventLootItem")
end

function TBHarvestEyeAction:update()
    self.character:faceThisObject(self.body)
end

function TBHarvestEyeAction:complete()
    if self:isValid() then
        Transplant.harvest(self.character, self.body)
    end
    return true
end

function TBHarvestEyeAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return DURATION
end

function TBHarvestEyeAction:new(character, body)
    local o = ISBaseTimedAction.new(self, character)
    o.body = body
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

return TBHarvestEyeAction
