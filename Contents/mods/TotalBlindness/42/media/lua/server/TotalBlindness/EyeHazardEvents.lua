---The game events that can cost a character an eye (EyeHazards, design D19). In single player this is the player's own
---game; in multiplayer the server, which owns wounds and traits. A client never decides; it only tells the server that
---its character fell on the run, which a server cannot see [game run]. Such a word can harm nobody but its sender, and
---the server itself looks at what lies there.
---A server has no OnPlayerUpdate for its players, so it watches their wounds on its own tick (ten a second).
---Infected eyes (EyeInfection) move on every ten minutes of the game, on a server too.
require "TimedActions/ISDrinkFluidAction"
local Log = require("TotalBlindness/Log")
local EyeHazards = require("TotalBlindness/EyeHazards")
local EyeInfection = require("TotalBlindness/EyeInfection")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")

local EyeHazardEvents = {}

EyeHazardEvents.COMMAND_FALL = "eyeFall" -- a client: its character's face hit the ground

local FALL_PAUSE = 3000 -- ms: nobody can run, trip and land again sooner

local failed = {}
local lastFall = {} -- player -> ms, on a server

-- A failure is logged once and switches that cause off: the game's own action goes on.
local function guardedHere(name, fn, ...)
    if failed[name] then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        failed[name] = true
        Log.error("eye injuries (" .. name .. ") failed and are switched off: " .. tostring(err))
    end
end

-- For everything that decides: not on a client.
local function guarded(...)
    if not isClient() then
        guardedHere(...)
    end
end

local function watchFall(player)
    if not EyeHazards.watchFall(player) then
        return
    end
    if isClient() then
        sendClientCommand(player, EcholocationSkill.COMMAND_MODULE, EyeHazardEvents.COMMAND_FALL, {})
    else
        EyeHazards.onLanding(player)
    end
end

---Events.OnPlayerUpdate(player). A character nobody plays (another mod's) is left alone.
function EyeHazardEvents.onPlayerUpdate(player)
    if player:isLocalPlayer() and not player:isDead() then
        guarded("wounds", EyeHazards.watchWounds, player)
        guardedHere("falls", watchFall, player)
    end
end

---Events.OnClientCommand(module, command, player, args), on a server
function EyeHazardEvents.onClientCommand(module, command, player)
    if module ~= EcholocationSkill.COMMAND_MODULE or command ~= EyeHazardEvents.COMMAND_FALL or player == nil
        or player:isDead() then
        return
    end
    local now, last = getTimestampMs(), lastFall[player]
    if last == nil or now - last >= FALL_PAUSE then
        lastFall[player] = now
        guarded("falls", EyeHazards.onLanding, player)
    end
end

---Events.OnTick(), on a server. OnPlayerDeath does not fire there (IsoPlayer.OnDeath [bytecode]).
function EyeHazardEvents.onServerTick()
    local online = getOnlinePlayers()
    for i = 0, online:size() - 1 do
        local player = online:get(i)
        if not player:isDead() then
            guarded("wounds", EyeHazards.watchWounds, player)
        elseif EyeHazards.isWatched(player) then
            EyeHazardEvents.onPlayerDeath(player)
        end
    end
end

---Events.OnWeaponHitCharacter(attacker, victim, weapon, damage)
function EyeHazardEvents.onWeaponHitCharacter(attacker, victim, weapon)
    if instanceof(victim, "IsoPlayer") and not instanceof(victim, "IsoAnimal") then
        guarded("weapons", EyeHazards.onWeaponHit, attacker, victim, weapon)
    end
end

---Events.OnPlayerGetDamage(character, damageType, damage)
function EyeHazardEvents.onPlayerGetDamage(character, damageType, damage)
    if damageType == "CARHITDAMAGE" and instanceof(character, "IsoPlayer") then
        guarded("cars", EyeHazards.onCarHit, character, damage)
    end
end

---Events.OnPlayerDeath(player), in single player; on a server from its tick
function EyeHazardEvents.onPlayerDeath(player)
    EyeHazards.forget(player)
    guarded("infection", EyeInfection.forget, player)
end

---Events.EveryTenMinutes()
function EyeHazardEvents.everyTenMinutes()
    local online = isServer() and getOnlinePlayers() or nil
    local present = {}
    for i = 0, (online and online:size() or getNumActivePlayers()) - 1 do
        local player
        if online then player = online:get(i) else player = getSpecificPlayer(i) end
        if player ~= nil and not player:isDead() then
            present[player] = true
            guarded("infection", EyeInfection.everyTenMinutes, player)
        end
    end
    if online then
        EyeHazards.forgetOthers(present)
        for player in pairs(lastFall) do
            if not present[player] then
                lastFall[player] = nil
            end
        end
    end
end

---Rolls once per drink, at its first gulp, by what the container held before it.
function EyeHazardEvents.wrapDrinking(action)
    local updateEat = action.updateEat
    action.updateEat = function(self, ...)
        local effect
        guarded("poison", function()
            effect = self.fluidContainer:getPoisonEffect()
        end)
        updateEat(self, ...)
        if not self.tbEyesRolled and EyeHazards.isDeadly(effect) and (self.consumedRatio or 0) > 0 then
            self.tbEyesRolled = true
            guarded("poison", EyeHazards.strike, self.character, EyeHazards.POISON, nil)
        end
    end
end

local function add(name, handler)
    if Events[name] ~= nil then
        Events[name].Add(handler)
    else
        Log.warn("Events." .. name .. " is not available; some causes of eye injuries will not work")
    end
end

if isServer() then
    add("OnTick", EyeHazardEvents.onServerTick)
    add("OnClientCommand", EyeHazardEvents.onClientCommand)
else
    add("OnPlayerUpdate", EyeHazardEvents.onPlayerUpdate)
end
add("OnWeaponHitCharacter", EyeHazardEvents.onWeaponHitCharacter)
add("OnPlayerGetDamage", EyeHazardEvents.onPlayerGetDamage)
add("OnPlayerDeath", EyeHazardEvents.onPlayerDeath)
add("EveryTenMinutes", EyeHazardEvents.everyTenMinutes)
if ISDrinkFluidAction ~= nil and ISDrinkFluidAction.updateEat ~= nil then
    EyeHazardEvents.wrapDrinking(ISDrinkFluidAction)
else
    Log.warn("ISDrinkFluidAction is not as expected; poison will not harm the eyes")
end

return EyeHazardEvents
