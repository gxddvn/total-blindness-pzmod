---Prefixed logging to console.txt.
---info/warn/error are for rare events (boot, state changes, problems) and always print.
---debug is for detail and prints only when debug logging is on (Config.debugLogging).
local Config = require("TotalBlindness/Config")

-- Loader probe: counts how often the game executes this file. Main reports it at boot
-- (docs/architecture.md, "Module loading").
TotalBlindness = TotalBlindness or {}
TotalBlindness.logModuleRuns = (TotalBlindness.logModuleRuns or 0) + 1

local Log = {}

local PREFIX = "[TotalBlindness] "

local function isDebug()
    if Config.debugLogging ~= nil then
        return Config.debugLogging
    end
    return isDebugEnabled() == true
end

function Log.info(message)
    print(PREFIX .. tostring(message))
end

function Log.warn(message)
    print(PREFIX .. "WARN: " .. tostring(message))
end

function Log.error(message)
    print(PREFIX .. "ERROR: " .. tostring(message))
end

function Log.debug(message)
    if isDebug() then
        print(PREFIX .. "DEBUG: " .. tostring(message))
    end
end

return Log
