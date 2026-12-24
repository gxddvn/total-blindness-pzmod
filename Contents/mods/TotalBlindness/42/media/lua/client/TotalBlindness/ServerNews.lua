---What a multiplayer server tells this client: texts to show over the player (Notice), and every player's eyes
---(server/TotalBlindness/EyesServer.lua): a client knows the traits of its own character only.
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local Eyes = require("TotalBlindness/Eyes")
local Notice = require("TotalBlindness/Notice")

local ServerNews = {}

local ASK_MS = 2000

local askAt = {} -- player index -> when to ask for everybody's eyes (again), until the server has answered

-- The client's own character with that online id (split screen: one of several), and their index.
local function own(id)
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player ~= nil and player:getOnlineID() == id then
            return player, i
        end
    end
    return nil
end

---Events.OnServerCommand(module, command, args)
function ServerNews.onServerCommand(module, command, args)
    if module ~= EcholocationSkill.COMMAND_MODULE or args == nil then
        return
    end
    if command == Notice.COMMAND then
        local player = own(args.id)
        if player ~= nil then
            Notice.show(player, args.key, args.good)
        end
    elseif command == Eyes.COMMAND then
        Eyes.tell(args.id, args)
    elseif command == Eyes.COMMAND_ASK then
        local _, playerIndex = own(args.id)
        if playerIndex ~= nil then
            askAt[playerIndex] = nil
        end
    end
end

---Events.OnCreatePlayer: a new character has to learn everybody's eyes, and everybody theirs.
function ServerNews.onPlayerCreated(playerIndex)
    askAt[playerIndex] = isClient() and 0 or nil
end

---Events.OnPlayerUpdate: asks until there is an answer. The server does not know a character who has just entered yet, and
---what they send then is lost [game run].
function ServerNews.update(playerIndex, player)
    local at = askAt[playerIndex]
    if at ~= nil and getTimestampMs() >= at then
        askAt[playerIndex] = getTimestampMs() + ASK_MS
        sendClientCommand(player, EcholocationSkill.COMMAND_MODULE, Eyes.COMMAND_ASK, {})
    end
end

return ServerNews
