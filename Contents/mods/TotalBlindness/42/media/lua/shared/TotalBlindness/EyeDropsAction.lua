---The timed action of putting in eye drops (EyeInfection). A global class in shared code, like the serum's, so a
---multiplayer server can rebuild it by name (its parameters are named as its fields for that); the result is applied in
---complete(), which runs in single player and on the server.
require "TimedActions/ISBaseTimedAction"
local EyeInfection = require("TotalBlindness/EyeInfection")
local Lang = require("TotalBlindness/Lang")

TBEyeDropsAction = ISBaseTimedAction:derive("TBEyeDropsAction")

local DURATION = 150 -- ticks

function TBEyeDropsAction:isValid()
    if not EyeInfection.dropsHelp(self.character) then
        return false
    end
    if isClient() and self.item then
        return self.character:getInventory():containsID(self.item:getID())
    end
    return self.character:getInventory():contains(self.item)
end

function TBEyeDropsAction:start()
    if isClient() and self.item then
        self.item = self.character:getInventory():getItemById(self.item:getID())
    end
    self.item:setJobType(Lang.text("UI_TotalBlindness_EyeDrops"))
    self.item:setJobDelta(0.0)
    self:setActionAnim(CharacterActionAnims.TakePills)
    self:setOverrideHandModels(nil, self.item)
end

function TBEyeDropsAction:update()
    self.item:setJobDelta(self:getJobDelta())
end

function TBEyeDropsAction:stop()
    self.item:setJobDelta(0.0)
    ISBaseTimedAction.stop(self)
end

function TBEyeDropsAction:perform()
    self.item:setJobDelta(0.0)
    ISBaseTimedAction.perform(self)
end

function TBEyeDropsAction:complete()
    EyeInfection.applyDrops(self.character, self.item)
    return true
end

function TBEyeDropsAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return DURATION
end

function TBEyeDropsAction:new(character, item)
    local o = ISBaseTimedAction.new(self, character)
    o.item = item
    o.maxTime = o:getDuration()
    return o
end

return TBEyeDropsAction
