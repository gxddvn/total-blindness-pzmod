---The server's side of the eyes in multiplayer (design D19). Traits go only to the player they belong to, so the
---server tells every client about everybody's eyes: a surgeon has to see whom they can treat, a doctor what is wrong.
---With them go the course of an infection and the eye drops (EyeInfection): not even the player's own client knows those.
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local Eyes = require("TotalBlindness/Eyes")
local EyeInfection = require("TotalBlindness/EyeInfection")

local EyesServer = {}

local ASK_PAUSE = 1000 -- ms: a client asks again after 2000 at the soonest (ServerNews)

local toldCourse = {} -- online id -> the course last sent
local askedAt = {}    -- online id -> ms of the last answer

local function recordOf(player)
    return { id = player:getOnlineID(), traits = Eyes.traits(player),
        course = Eyes.anyInfected(player) and EyeInfection.courseOf(player) or nil,
        dropsUntil = EyeInfection.dropsUntil(player) }
end

---Tells every client about one player's eyes.
function EyesServer.publish(player)
    local record = recordOf(player)
    toldCourse[record.id] = record.course
    sendServerCommand(EcholocationSkill.COMMAND_MODULE, Eyes.COMMAND, record)
end

---A player entered the game: they learn about the others, and the others about them. An online id is used again when
---its player has left, so healthy eyes are told too.
function EyesServer.onAsk(player)
    local id, now = player:getOnlineID(), getTimestampMs()
    if askedAt[id] ~= nil and now - askedAt[id] < ASK_PAUSE then
        return -- every answer goes to everybody: one client must not be able to flood the server
    end
    askedAt[id] = now
    local online = getOnlinePlayers()
    for i = 0, online:size() - 1 do
        local other = online:get(i)
        if other ~= player then
            sendServerCommand(player, EcholocationSkill.COMMAND_MODULE, Eyes.COMMAND, recordOf(other))
        end
    end
    EyesServer.publish(player)
    sendServerCommand(player, EcholocationSkill.COMMAND_MODULE, Eyes.COMMAND_ASK, { id = id })
end

---Events.EveryOneMinute: medicine began or stopped working.
function EyesServer.everyMinute()
    local online = getOnlinePlayers()
    for i = 0, online:size() - 1 do
        local player = online:get(i)
        if Eyes.anyInfected(player) and EyeInfection.courseOf(player) ~= toldCourse[player:getOnlineID()] then
            EyesServer.publish(player)
        end
    end
end

---Events.OnClientCommand(module, command, player, args)
function EyesServer.onClientCommand(module, command, player)
    if module == EcholocationSkill.COMMAND_MODULE and command == Eyes.COMMAND_ASK and player ~= nil then
        EyesServer.onAsk(player)
    end
end

if isServer() then
    Eyes.onChange = EyesServer.publish
    Events.OnClientCommand.Add(EyesServer.onClientCommand)
    Events.EveryOneMinute.Add(EyesServer.everyMinute)
end

return EyesServer
