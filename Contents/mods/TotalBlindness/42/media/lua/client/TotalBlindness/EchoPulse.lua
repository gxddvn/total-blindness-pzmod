---Sends one echolocation wave and shows what it reaches: it captures a snapshot (EcholocationScan), hands it to the
---renderer and lets spatial memory learn from it. The click sends one from the player (EcholocationController); a
---sound the player makes sends one from where it was made (OwnSounds, design D9); a zombie reeling, falling or landing
---sends one from itself (ZombieReactions), and the running engine of the player's car one from the car (EngineEcho,
---design D15).
local EcholocationScan = require("TotalBlindness/EcholocationScan")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
local SpatialMemory = require("TotalBlindness/SpatialMemory")

local EchoPulse = {}

---The last pulse of any kind, for DebugOverlay: { kind, radius, shapes, entities, vehicles, ms }, with the click's
---own fields (automatic, noise) added by EcholocationController.
EchoPulse.last = nil

---@param player IsoPlayer who perceives it
---@param radius number tiles the wave reaches
---@param automatic boolean memory learns from it as from an automatic pulse (less than from a click)
---@param kind string what sent it, for the debug line: "click", "auto", "door", "window", "action", "swing", "object",
---  "reel", "fall", "land", "engine"
---@param x number|nil where it is sent from; the player's position when nil
---@param source any|nil the character whose sound it is: caught in it whatever the scan finds (EcholocationScan.capture)
---@return table snapshot
function EchoPulse.send(player, radius, automatic, kind, x, y, z, source)
    local now = getTimestampMs()
    local snapshot, reached = EcholocationScan.capture(player, radius, now, automatic, x, y, z, source)
    snapshot.background = kind == "engine" -- the first to make room for others (EcholocationRenderer.show)
    EcholocationRenderer.show(player:getPlayerNum(), snapshot)
    SpatialMemory.learnFromPulse(player, snapshot, reached, automatic)
    EchoPulse.last = {
        kind = kind,
        radius = radius,
        shapes = #snapshot.shapes,
        entities = #snapshot.entities,
        vehicles = #snapshot.vehicles,
        ms = getTimestampMs() - now,
    }
    return snapshot
end

return EchoPulse
