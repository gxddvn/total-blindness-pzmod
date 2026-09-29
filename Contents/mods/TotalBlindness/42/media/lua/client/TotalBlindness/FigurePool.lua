---Frozen character figures for one player: UI models (ISUI3DModel, like PlayerAvatar) standing at world
---positions over the darkness, facing where the character faced, holding one pose, with dark scan lines over
---them. This is the scan language for characters (spec v2 §27), shared by pulse snapshots (FrozenEntities)
---and recognized sounds (SoundFigures). A figure never follows the real character.
local ModelLayout = require("TotalBlindness/ModelLayout")

local FigurePool = {}
FigurePool.__index = FigurePool

FigurePool.ANIMAL = "animal"           -- figure kind that needs the animal's own animation set
local HUMAN_ANIM_SET = "player-avatar" -- UI3DModel's default animation set, for people and zombies

---Dark horizontal lines over a figure, so it reads as scanned like the rest of the picture.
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

local function createSlot(playerIndex)
    local panel = ISUI3DModel:new(0, 0, 1, 1)
    panel:initialise()
    panel.onMouseDown = ignoreMouse
    panel.onMouseUp = ignoreMouse
    panel.onMouseMove = ignoreMouse
    panel.onMouseMoveOutside = ignoreMouse
    local slot = { panel = panel }
    panel.prerender = function(self)
        local figure = slot.figure
        if figure == nil then
            return
        end
        ModelLayout.place(self, slot, playerIndex, figure.x, figure.y, figure.z)
        slot.stripes:setWidth(slot.width or 1)
        slot.stripes:setHeight(slot.height or 1)
        ISUIElement.prerender(self)
        -- One pose: without animation the engine still poses the model once, at a fixed frame of its current
        -- animation, so it never shows a bind pose (docs/game-api.md §8).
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

---@param playerIndex integer whose screen the figures are placed on
function FigurePool.new(playerIndex)
    return setmetatable({ playerIndex = playerIndex, slots = {} }, FigurePool)
end

---Puts a character into slot i, hidden until shown.
---@param figure table { object, kind, x, y, z, dir }: object is the character whose look is copied now
function FigurePool:assign(i, figure)
    local slot = self.slots[i]
    if slot == nil then
        slot = createSlot(self.playerIndex)
        self.slots[i] = slot
    end
    slot.figure = figure
    -- Animals have their own animation sets (as in vanilla ISAnimalUI); a reused slot must get its set back.
    if figure.kind == FigurePool.ANIMAL then
        slot.panel:setAnimSetName(figure.object:GetAnimSetName())
    else
        slot.panel:setAnimSetName(HUMAN_ANIM_SET)
    end
    slot.panel:setCharacter(figure.object)
    slot.panel:setDirection(figure.dir)
    slot.panel:setState("idle")
    slot.panel:setVisible(false)
end

---@return table|nil the figure in slot i
function FigurePool:figure(i)
    local slot = self.slots[i]
    return slot and slot.figure
end

---Shows or hides slot i; an empty slot stays hidden.
function FigurePool:setShown(i, shown)
    local slot = self.slots[i]
    if slot == nil then
        return
    end
    shown = shown and slot.figure ~= nil
    if slot.panel:isVisible() ~= shown then
        slot.panel:setVisible(shown)
    end
end

---Empties slot i.
function FigurePool:release(i)
    local slot = self.slots[i]
    if slot ~= nil then
        slot.figure = nil
        slot.panel:setVisible(false)
    end
end

---@return integer slots created so far
function FigurePool:count()
    return #self.slots
end

---Empties every slot but keeps the models for later.
function FigurePool:releaseAll()
    for i = 1, #self.slots do
        self:release(i)
    end
end

---Removes the models from the UI entirely (death, new character), so none outlives its game session.
function FigurePool:destroy()
    for i = 1, #self.slots do
        self.slots[i].panel:removeFromUIManager()
    end
    self.slots = {}
end

return FigurePool
