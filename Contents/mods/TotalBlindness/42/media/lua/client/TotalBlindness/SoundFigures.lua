---Recognized characters heard by a blind player (spec v2 §23, §27): a zombie's growl, a person's or an
---animal's noise shows a figure of that character (FigurePool) where it was when heard, frozen, for as
---long as the sound lasts. It reads the sounds from EchoStore, like SoundRenderer; Hearing never draws.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundClassifier = require("TotalBlindness/SoundClassifier")
local FigurePool = require("TotalBlindness/FigurePool")
local Darkness = require("TotalBlindness/Darkness")

local SoundFigures = {}

local VISIBLE_FROM = 0.2 -- the sound's fade below which its figure is hidden

---playerIndex -> { pool = FigurePool, events = { [slot] = EchoEvent } }
local players = {}
local failed = false

local function isFigure(event)
    return event.kind == EchoEvent.SOUND and event.recognition == SoundClassifier.RECOGNIZED
        and event.reveal ~= nil and SoundClassifier.shownAs(event.category) == SoundClassifier.FIGURE
end

local function stateFor(playerIndex)
    local state = players[playerIndex]
    if state == nil then
        state = { pool = FigurePool.new(playerIndex), events = {} }
        players[playerIndex] = state
    end
    return state
end

---A free slot, or the one showing the oldest sound if it is older than this one; nil when every figure
---shown is newer.
local function slotFor(state, event)
    local oldest, oldestTime
    for i = 1, Config.hearing.maxFigures do
        local shown = state.events[i]
        if shown == nil then
            return i
        end
        if oldestTime == nil or shown.time < oldestTime then
            oldest, oldestTime = i, shown.time
        end
    end
    if event.time > oldestTime then
        return oldest
    end
    return nil
end

local current -- the state being updated, for placeNew (no closure per frame)

---A new recognized character gets a figure; the event remembers it has one.
local function placeNew(event)
    if event.hasFigure or not isFigure(event) then
        return
    end
    event.hasFigure = true
    local slot = slotFor(current, event)
    if slot == nil then
        return
    end
    local reveal = event.reveal
    current.pool:assign(slot, { object = reveal.object, kind = event.category, x = reveal.x, y = reveal.y,
        z = reveal.z, dir = reveal.dir })
    current.events[slot] = event
end

local function update(playerIndex, now)
    local state = stateFor(playerIndex)
    current = state
    EchoStore.forEach(playerIndex, placeNew)
    -- Figures last as long as their sound. Slots are numbered, so they are walked by number: nothing is
    -- removed from a table while pairs() walks it.
    for slot = 1, Config.hearing.maxFigures do
        local event = state.events[slot]
        if event ~= nil then
            local shown = EchoEvent.fade(event.time, event.duration, now, 1.2) >= VISIBLE_FROM
            state.pool:setShown(slot, shown)
            if not shown then
                state.pool:release(slot)
                state.events[slot] = nil
            end
        end
    end
end

local function hide(playerIndex)
    local state = players[playerIndex]
    if state ~= nil and next(state.events) ~= nil then
        state.pool:releaseAll()
        state.events = {}
    end
end

local function renderAll()
    local now = getTimestampMs()
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        if player ~= nil and not player:isDead() then
            update(playerIndex, now)
        else
            hide(playerIndex)
        end
    end
end

---OnPreUIDraw. A failure is logged once and switches sound figures off instead of erroring every frame.
function SoundFigures.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    if not ok then
        failed = true
        Log.error("sound figures failed and are switched off: " .. tostring(err))
        for playerIndex in pairs(players) do
            pcall(hide, playerIndex)
        end
    end
end

---Removes the player's figures from the UI entirely (death, new character).
---@param playerIndex integer
function SoundFigures.reset(playerIndex)
    local state = players[playerIndex]
    if state ~= nil then
        state.pool:destroy()
        players[playerIndex] = nil
    end
end

return SoundFigures
