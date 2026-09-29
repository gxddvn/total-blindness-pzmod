---Frozen characters of a player's latest snapshot (spec v2 §9–10, §27, §65). Each character a pulse reached
---(zombie, animal, another player) is shown as a UI model (ISUI3DModel, like PlayerAvatar) where it stood
---and facing where it faced, with its animation stopped and dark scan lines over it. The real character
---keeps moving; the model never follows it. Models appear when the wave front reaches them and disappear
---when the snapshot has faded.
local ModelLayout = require("TotalBlindness/ModelLayout")
local GeometryScanner = require("TotalBlindness/GeometryScanner")

local FrozenEntities = {}

local POOL_SIZE = 12
local VISIBLE_FROM = 0.15 -- snapshot visibility below which the models are hidden
local HUMAN_ANIM_SET = "player-avatar" -- UI3DModel's default animation set, for people and zombies

---Dark horizontal lines over a model, so it reads as scanned like the rest of the picture.
local StripeOverlay = ISUIElement:derive("TotalBlindnessStripeOverlay")

function StripeOverlay:render()
    local width, height = self:getWidth(), self:getHeight()
    for y = 0, height, 3 do
        self:drawRect(0, y, width, 1, 0.55, 0, 0, 0)
    end
end

local function ignoreMouse()
    return false
end

---playerIndex -> { slots = { { panel, stripes, entity, width, height } }, snapshot = table|nil, front = number }
local pools = {}

local function createSlot(playerIndex)
    local panel = ISUI3DModel:new(0, 0, 1, 1)
    panel:initialise()
    panel.onMouseDown = ignoreMouse
    panel.onMouseUp = ignoreMouse
    panel.onMouseMove = ignoreMouse
    panel.onMouseMoveOutside = ignoreMouse
    local slot = { panel = panel }
    panel.prerender = function(self)
        local entity = slot.entity
        if entity == nil then
            return
        end
        ModelLayout.place(self, slot, playerIndex, entity.x, entity.y, entity.z)
        slot.stripes:setWidth(slot.width or 1)
        slot.stripes:setHeight(slot.height or 1)
        ISUIElement.prerender(self)
        -- A snapshot: the model holds one pose. Without animation the engine still poses it once, at a fixed
        -- frame of its current animation, so it never shows a bind pose (docs/game-api.md §8).
        self.javaObject:setAnimate(false)
    end
    panel:addToUIManager()
    panel:setWantMouseEvents(false)
    panel:setIsometric(true)
    panel:setVisible(false)
    local stripes = StripeOverlay:new(0, 0, 1, 1)
    panel:addChild(stripes)
    stripes:setWantMouseEvents(false)
    slot.stripes = stripes
    panel:backMost()
    return slot
end

local function poolFor(playerIndex)
    local pool = pools[playerIndex]
    if pool == nil then
        pool = { slots = {} }
        pools[playerIndex] = pool
    end
    return pool
end

---Assigns the snapshot's entities to model slots. Models stay hidden until the wave reaches them.
---@param snapshot table from EcholocationScan.capture
function FrozenEntities.show(playerIndex, snapshot)
    local pool = poolFor(playerIndex)
    pool.snapshot = snapshot
    local entities = snapshot.entities
    for i = 1, math.min(#entities, POOL_SIZE) do
        local slot = pool.slots[i]
        if slot == nil then
            slot = createSlot(playerIndex)
            pool.slots[i] = slot
        end
        local entity = entities[i]
        slot.entity = entity
        -- Animals have their own animation sets (as in vanilla ISAnimalUI); a reused slot must get its set back.
        if entity.kind == GeometryScanner.ANIMAL then
            slot.panel:setAnimSetName(entity.object:GetAnimSetName())
        else
            slot.panel:setAnimSetName(HUMAN_ANIM_SET)
        end
        slot.panel:setCharacter(entity.object)
        slot.panel:setDirection(entity.dir)
        slot.panel:setState("idle")
        slot.panel:setVisible(false)
    end
    for i = #entities + 1, #pool.slots do
        pool.slots[i].entity = nil
        pool.slots[i].panel:setVisible(false)
    end
end

---Runs every frame: shows the models the front has reached while the snapshot is visible enough.
---@param front number current front radius (tiles)
---@param visibility number 0..1
function FrozenEntities.update(playerIndex, front, visibility)
    local pool = pools[playerIndex]
    if pool == nil then
        return
    end
    for i = 1, #pool.slots do
        local slot = pool.slots[i]
        local show = slot.entity ~= nil and visibility >= VISIBLE_FROM and slot.entity.dist <= front
        if slot.panel:isVisible() ~= show then
            slot.panel:setVisible(show)
        end
    end
end

---Hides everything for the player but keeps the models for the next snapshot (blindness lost).
function FrozenEntities.clear(playerIndex)
    local pool = pools[playerIndex]
    if pool == nil then
        return
    end
    for i = 1, #pool.slots do
        pool.slots[i].entity = nil
        pool.slots[i].panel:setVisible(false)
    end
    pool.snapshot = nil
end

---Removes the player's models from the UI entirely (death, new character, loaded save), so no panel
---outlives the game session it was made in.
function FrozenEntities.reset(playerIndex)
    local pool = pools[playerIndex]
    if pool == nil then
        return
    end
    for i = 1, #pool.slots do
        pool.slots[i].panel:removeFromUIManager()
    end
    pools[playerIndex] = nil
end

return FrozenEntities
