---Each eye of a character (design D19): healthy, blind (still there, but it sees nothing) or lost (gone). An eye that
---got hurt during the game is kept as one of four hidden traits, so the game saves it with the character and sends it
---to the player (docs/game-api.md §2). A healthy eye can be infected (EyeInfection), two more traits: it still sees.
---Total Blindness picked at character creation is both eyes blind.
---Only this module and BlindnessManager look at these traits. An eye changes where the game keeps the character: in
---single player, or on the server in multiplayer. A client gets the traits of its own character only; about the other
---players' eyes the server tells it (server/TotalBlindness/EyesServer.lua), and that is what it answers with here.
local Log = require("TotalBlindness/Log")
local Registries = require("TotalBlindness/Registries")

local Eyes = {}

Eyes.LEFT = "left"
Eyes.RIGHT = "right"
Eyes.SIDES = { Eyes.LEFT, Eyes.RIGHT }

Eyes.HEALTHY = "healthy"
Eyes.BLIND = "blind"
Eyes.LOST = "lost"

Eyes.COMMAND = "eyes"        -- the server tells about a player's eyes: { id, traits = { trait id = true }, course, dropsUntil }
Eyes.COMMAND_ASK = "eyesAsk" -- a client entered the game and asks for them; back: that was everybody

---Called with the player when an eye changed (EyesServer).
Eyes.onChange = nil

local INJURIES = { Eyes.LOST, Eyes.BLIND }
local PF_TRAITS = 0x00000002 -- sendSyncPlayerFields (vanilla ISReadABook.lua:372)

local told = {} -- on a client: online id -> what the server told last

---@param record table { traits = { trait id = true }, course = string|nil, dropsUntil = world hours|nil }
function Eyes.tell(id, record)
    told[id] = record
end

---@return string|nil the course of the infection as the server told it (EyeInfection.courseOf)
function Eyes.toldCourse(player)
    local record = told[player:getOnlineID()]
    return record ~= nil and record.course or nil
end

---@return number|nil until when the eye drops work, in world hours, as the server told it (EyeInfection.dropsHours)
function Eyes.toldDropsUntil(player)
    local record = told[player:getOnlineID()]
    return record ~= nil and record.dropsUntil or nil
end

local function has(player, id)
    if isClient() and not player:isLocalPlayer() then
        local record = told[player:getOnlineID()]
        return record ~= nil and record.traits ~= nil and record.traits[id] == true
    end
    local trait = Registries.getTrait(id)
    return trait ~= nil and player:hasTrait(trait)
end

---@return boolean whether the character has the trait picked at character creation
function Eyes.bornBlind(player)
    return has(player, Registries.TOTAL_BLINDNESS_TRAIT_ID)
end

---The traits about the eyes that a character has.
---@return table trait id -> true
function Eyes.traits(player)
    local traits = {}
    if Eyes.bornBlind(player) then
        traits[Registries.TOTAL_BLINDNESS_TRAIT_ID] = true
    end
    for i = 1, #Eyes.SIDES do
        for _, id in pairs(Registries.EYE_TRAIT_IDS[Eyes.SIDES[i]]) do
            if has(player, id) then
                traits[id] = true
            end
        end
    end
    return traits
end

---What happened to an eye during the game.
---@return string|nil Eyes.BLIND, Eyes.LOST, or nil (nothing, or blind from the start)
function Eyes.injury(player, side)
    local ids = Registries.EYE_TRAIT_IDS[side]
    for i = 1, #INJURIES do
        if has(player, ids[INJURIES[i]]) then
            return INJURIES[i]
        end
    end
    return nil
end

---@return string Eyes.HEALTHY, Eyes.BLIND or Eyes.LOST
function Eyes.state(player, side)
    return Eyes.injury(player, side) or (Eyes.bornBlind(player) and Eyes.BLIND) or Eyes.HEALTHY
end

---@return boolean whether both eyes went out during the game
function Eyes.bothInjured(player)
    return Eyes.injury(player, Eyes.LEFT) ~= nil and Eyes.injury(player, Eyes.RIGHT) ~= nil
end

---@return boolean whether an eye is there but blind: what the serum and the surgery can give its sight back
function Eyes.anyBlind(player)
    return Eyes.state(player, Eyes.LEFT) == Eyes.BLIND or Eyes.state(player, Eyes.RIGHT) == Eyes.BLIND
end

---@return boolean whether an eye is gone: only a new one helps (Transplant)
function Eyes.anyLost(player)
    return Eyes.state(player, Eyes.LEFT) == Eyes.LOST or Eyes.state(player, Eyes.RIGHT) == Eyes.LOST
end

---@return boolean whether an eye that sees is infected
function Eyes.infected(player, side)
    return has(player, Registries.EYE_TRAIT_IDS[side].infected)
end

function Eyes.anyInfected(player)
    return Eyes.infected(player, Eyes.LEFT) or Eyes.infected(player, Eyes.RIGHT)
end

local function setTrait(player, id, wanted)
    local trait = Registries.getTrait(id)
    if trait == nil then
        Log.error("trait '" .. id .. "' is not registered; media/registries.lua did not run or failed")
        return
    end
    if player:hasTrait(trait) ~= wanted then
        local traits = player:getCharacterTraits()
        if wanted then
            traits:add(trait)
        else
            traits:remove(trait)
        end
    end
end

local function keep(player, side, state)
    local ids = Registries.EYE_TRAIT_IDS[side]
    for i = 1, #INJURIES do
        setTrait(player, ids[INJURIES[i]], INJURIES[i] == state)
    end
    if state ~= Eyes.HEALTHY then
        setTrait(player, ids.infected, false)
    end
end

local function described(player, side)
    return side .. " " .. Eyes.state(player, side) .. (Eyes.infected(player, side) and " (infected)" or "")
end

local function changed(player)
    sendSyncPlayerFields(player, PF_TRAITS)
    Log.info("eyes of " .. tostring(player:getUsername()) .. ": " .. described(player, Eyes.LEFT) .. ", "
        .. described(player, Eyes.RIGHT))
    if Eyes.onChange ~= nil then
        Eyes.onChange(player)
    end
end

---Puts one eye in a state. Someone blind from the start has their eyes kept one by one from then on.
---@param state string Eyes.HEALTHY, Eyes.BLIND or Eyes.LOST
---@return boolean whether anything changed
function Eyes.set(player, side, state)
    if Eyes.state(player, side) == state then
        return false
    end
    if Eyes.bornBlind(player) then
        setTrait(player, Registries.TOTAL_BLINDNESS_TRAIT_ID, false)
        for i = 1, #Eyes.SIDES do
            keep(player, Eyes.SIDES[i], Eyes.BLIND)
        end
    end
    keep(player, side, state)
    changed(player)
    return true
end

---Marks an eye that sees as infected, or clean again.
---@return boolean whether anything changed
function Eyes.setInfected(player, side, infected)
    if Eyes.infected(player, side) == infected or (infected and Eyes.state(player, side) ~= Eyes.HEALTHY) then
        return false
    end
    setTrait(player, Registries.EYE_TRAIT_IDS[side].infected, infected)
    changed(player)
    return true
end

---Gives every blind eye its sight back; a lost one stays lost.
---@return integer how many eyes see again
function Eyes.restoreSight(player)
    local restored = 0
    for i = 1, #Eyes.SIDES do
        local side = Eyes.SIDES[i]
        if Eyes.state(player, side) == Eyes.BLIND then
            restored = restored + 1
        end
    end
    if restored == 0 then
        return 0
    end
    setTrait(player, Registries.TOTAL_BLINDNESS_TRAIT_ID, false)
    for i = 1, #Eyes.SIDES do
        if Eyes.injury(player, Eyes.SIDES[i]) == Eyes.BLIND then
            keep(player, Eyes.SIDES[i], Eyes.HEALTHY)
        end
    end
    changed(player)
    return restored
end

return Eyes
