---Reading aloud (spec v2 §46–47): whoever reads a skill book, printed or braille, reads it to the players
---around them. A listener gets the pages read while they were there, and so the book's XP multiplier, exactly
---as vanilla gives it to the reader (ISReadABook.checkMultiplier). It needs real presence (§47): close by
---(sandbox ReadAloudRadius), same floor and same room, staying put, awake, not reading themselves and not deaf;
---at most ReadAloudMaxListeners, the nearest. The book must suit the listener's level, as for reading.
---It follows vanilla's page counting: in single player ISReadABook:update counts pages; on a multiplayer server
---update does not run, and pages are counted in animEvent("ReadAPage"), emulated by serverStart
---(ISReadABook.lua:390-440). The global addXpMultiplier sends the multiplier to the listener's client
---(docs/game-api.md §8). Pages are shared from the start of a reading (seeded in start/serverStart) to its end
---(flushed in complete).
---Audiobooks, TV and radio need nothing here: vanilla already shares them (ISRadioInteractions).
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")
local Lang = require("TotalBlindness/Lang")

local ReadAloud = {}

local CHECK_TICKS = 30 -- game ticks between checks while a book is read

---Pure: whether a player can follow a reader. info: { dist, sameFloor, sameRoom, moving, reading, asleep,
---deaf, dead }
function ReadAloud.canListen(info, radius)
    return info.dist <= radius and info.sameFloor and info.sameRoom and not info.moving and not info.reading
        and not info.asleep and not info.deaf and not info.dead
end

---Pure: vanilla's rule for which books a character can learn from (doLiteratureMenu): not more than one
---level ahead, and not already past it.
function ReadAloud.canLearn(level, bookLevel, bookMaxLevel)
    return bookLevel <= level + 1 and bookMaxLevel > level
end

---Pure: pages heard after the reader read `delta` more, capped at the book and at the reader's page (hearing
---the same pages twice, from two readers, teaches nothing new), and the multiplier those pages give (vanilla
---checkMultiplier: every 10 % of the book adds 10 % of the book's maximum).
---@return integer pages, number multiplier
function ReadAloud.progress(heard, delta, total, maxMultiplier, readerPage)
    local pages = math.min(total, heard + delta, readerPage or total)
    pages = math.max(pages, heard)
    local percent = math.min(100, pages / total * 100)
    return pages, math.floor(percent / 10) * (maxMultiplier / 10)
end

local function candidates()
    local list = {}
    if isServer() then
        local online = getOnlinePlayers()
        for i = 0, online:size() - 1 do
            list[#list + 1] = online:get(i)
        end
    else
        for playerIndex = 0, 3 do
            local player = getSpecificPlayer(playerIndex)
            if player ~= nil then
                list[#list + 1] = player
            end
        end
    end
    return list
end

local function infoFor(reader, listener, deafTrait)
    local dx, dy = listener:getX() - reader:getX(), listener:getY() - reader:getY()
    local readerSquare, listenerSquare = reader:getCurrentSquare(), listener:getCurrentSquare()
    return {
        dist = math.sqrt(dx * dx + dy * dy),
        sameFloor = math.floor(listener:getZ()) == math.floor(reader:getZ()),
        sameRoom = readerSquare ~= nil and listenerSquare ~= nil and readerSquare:getRoom() == listenerSquare:getRoom(),
        moving = listener:isPlayerMoving(),
        reading = listener:isReading(),
        asleep = listener:isAsleep(),
        deaf = deafTrait ~= nil and listener:hasTrait(deafTrait),
        dead = listener:isDead(),
    }
end

local function nearerFirst(a, b)
    return a[2] < b[2]
end

---The players following this reader now, nearest first.
local function listenersOf(reader)
    local radius = Settings.get("ReadAloudRadius")
    local deafTrait = Registries.getTrait("base:deaf")
    local found = {}
    local players = candidates()
    for i = 1, #players do
        local listener = players[i]
        if listener ~= reader then
            local info = infoFor(reader, listener, deafTrait)
            if ReadAloud.canListen(info, radius) then
                found[#found + 1] = { listener, info.dist }
            end
        end
    end
    table.sort(found, nearerFirst)
    local limit = Settings.get("ReadAloudMaxListeners")
    for i = #found, limit + 1, -1 do
        found[i] = nil
    end
    return found
end

local function share(action, skillBook, delta, readerPage)
    local item = action.item
    local fullType, total = item:getFullType(), item:getNumberOfPages()
    local bookLevel, bookMaxLevel = item:getLvlSkillTrained(), item:getMaxLevelTrained()
    action.tbListeners = action.tbListeners or {}
    local share = Settings.get("ReadAloudPageShare")
    local listeners = listenersOf(action.character)
    for i = 1, #listeners do
        local listener = listeners[i][1]
        if ReadAloud.canLearn(listener:getPerkLevel(skillBook.perk), bookLevel, bookMaxLevel) then
            -- Pages are whole numbers: a share below 1 keeps its fractions per listener until they add up.
            local state = action.tbListeners[listener]
            local isNew = state == nil
            if isNew then
                state = { fraction = 0 }
                action.tbListeners[listener] = state
            end
            local credited = delta * share + state.fraction
            local whole = math.floor(credited)
            state.fraction = credited - whole
            local pages, multiplier = ReadAloud.progress(listener:getAlreadyReadPages(fullType), whole, total,
                action.maxMultiplier or 1, readerPage)
            listener:setAlreadyReadPages(fullType, pages)
            if isServer() then
                sendSyncPlayerFields(listener, 0x00000004) -- PF_AlreadyReadBook (vanilla ISReadABook.lua:372)
            end
            if multiplier > listener:getXp():getMultiplier(skillBook.perk) then
                addXpMultiplier(listener, skillBook.perk, multiplier, bookLevel, bookMaxLevel)
            end
            if isNew then
                HaloTextHelper.addGoodText(listener, Lang.text("IGUI_TotalBlindness_Listening"))
            end
        end
    end
end

local function skillBookOf(action)
    local item = action.item
    local skillBook = SkillBook ~= nil and item ~= nil and SkillBook[item:getSkillTrained()] or nil
    if skillBook == nil or item:getNumberOfPages() <= 0 then
        return nil
    end
    return skillBook
end

---Shares the pages read since the last share.
function ReadAloud.flush(action)
    local skillBook = skillBookOf(action)
    if skillBook == nil then
        return
    end
    local pages = action.item:getAlreadyReadPages()
    local last = action.tbLastPages or pages -- listeners only get pages read from now on
    action.tbLastPages = pages
    if pages > last then
        share(action, skillBook, pages - last, pages)
    end
end

---Where a reading starts: listeners get pages read from here on.
function ReadAloud.seed(action)
    if action.item ~= nil then
        action.tbLastPages = action.item:getAlreadyReadPages()
    end
end

---Single player: after vanilla's ISReadABook:update, every CHECK_TICKS.
function ReadAloud.tick(action)
    action.tbListenTimer = (action.tbListenTimer or 0) + getGameTime():getMultiplier()
    if action.tbListenTimer < CHECK_TICKS then
        return
    end
    action.tbListenTimer = 0
    ReadAloud.flush(action)
end

local installed = false
local failed = false

local function run(fn, action)
    if failed or not Settings.get("ReadAloud") then
        return
    end
    local ok, err = pcall(fn, action)
    if not ok then
        failed = true
        Log.error("reading aloud failed and is switched off: " .. tostring(err))
    end
end

local function singlePlayer()
    return not isClient() and not isServer()
end

---Wraps the reading action once (OnGameBoot, after vanilla's shared files have loaded): start and serverStart
---seed, update (single player) and animEvent "ReadAPage" (server) share as pages are counted, complete flushes.
function ReadAloud.install()
    if installed then
        return
    end
    if ISReadABook == nil or ISReadABook.update == nil or ISReadABook.complete == nil then
        Log.warn("ISReadABook not found yet; reading aloud is not installed")
        return
    end
    installed = true
    local originalStart = ISReadABook.start
    ISReadABook.start = function(self)
        originalStart(self)
        if singlePlayer() then
            run(ReadAloud.seed, self)
        end
    end
    if ISReadABook.serverStart ~= nil then
        local originalServerStart = ISReadABook.serverStart
        ISReadABook.serverStart = function(self)
            originalServerStart(self)
            run(ReadAloud.seed, self)
        end
    end
    local originalUpdate = ISReadABook.update
    ISReadABook.update = function(self)
        originalUpdate(self)
        if singlePlayer() then
            run(ReadAloud.tick, self)
        end
    end
    if ISReadABook.animEvent ~= nil then
        local originalAnimEvent = ISReadABook.animEvent
        ISReadABook.animEvent = function(self, event, parameter)
            originalAnimEvent(self, event, parameter)
            if event == "ReadAPage" and isServer() then
                run(ReadAloud.flush, self)
            end
        end
    end
    local originalComplete = ISReadABook.complete
    ISReadABook.complete = function(self)
        local result = originalComplete(self)
        if not isClient() then
            run(ReadAloud.flush, self)
        end
        return result
    end
end

-- Vanilla's shared/TimedActions load before shared/TotalBlindness, so the action is usually there already.
-- The events are fallbacks, also for a dedicated server; installing twice changes nothing.
if ISReadABook ~= nil then
    ReadAloud.install()
end
Events.OnGameBoot.Add(ReadAloud.install)
Events.OnServerStarted.Add(ReadAloud.install)

return ReadAloud
