---What a detected piece of furniture is (spec v3): its echolocation shape is a simplified outlined volume, and
---memory keeps "a table at X/Y", not a picture. The game names furniture in its tile properties: CustomName and
---GroupName (e.g. "Oak Round Table", "Chair", "Fridge"; vanilla reads them, e.g. ISMoveableSpriteProps) and, for
---containers, the container type ("counter", "wardrobe", "crate"). Pure Lua: no game calls.
local ObjectKinds = {}

---Categories, each drawn as its own simple volume (EchoPainter) and remembered by name (MemoryMap).
ObjectKinds.TABLE = "table"         -- a top on legs
ObjectKinds.SEAT = "seat"           -- a low seat with a back
ObjectKinds.COUCH = "couch"         -- a long low seat with a back
ObjectKinds.BED = "bed"             -- a long flat block
ObjectKinds.COUNTER = "counter"     -- a waist-high block
ObjectKinds.TALL = "tall"           -- a head-high block: wardrobe, fridge, locker
ObjectKinds.SHELF = "shelf"         -- a head-high frame with shelves
ObjectKinds.APPLIANCE = "appliance" -- a waist-high block with a top: stove, washer
ObjectKinds.FIXTURE = "fixture"     -- a low block: toilet, sink, bath
ObjectKinds.CRATE = "crate"         -- a knee-high block: crate, barrel, bin

---How each category is drawn: height (floor levels), inset from the tile edge, and extras.
ObjectKinds.SHAPES = {
    table = { height = 0.42, inset = 0.08, legs = true, topStripes = 2 },
    seat = { height = 0.25, inset = 0.22, legs = true, back = 0.62 },
    couch = { height = 0.28, inset = 0.08, back = 0.55 },
    bed = { height = 0.3, inset = 0.04 },
    counter = { height = 0.5, inset = 0.04 },
    tall = { height = 0.95, inset = 0.1 },
    shelf = { height = 0.95, inset = 0.1, shelves = 3 },
    appliance = { height = 0.5, inset = 0.08, topStripes = 2 },
    fixture = { height = 0.35, inset = 0.2 },
    crate = { height = 0.4, inset = 0.15 },
}

-- Words in a name (lower case), checked in order: the more specific first ("armchair" is a seat, "bedside
-- table" a table, "bookcase" a shelf).
local KEYWORDS = {
    { "bedside", ObjectKinds.TABLE }, { "nightstand", ObjectKinds.TABLE }, { "table", ObjectKinds.TABLE },
    { "desk", ObjectKinds.TABLE },
    { "couch", ObjectKinds.COUCH }, { "sofa", ObjectKinds.COUCH },
    { "chair", ObjectKinds.SEAT }, { "stool", ObjectKinds.SEAT }, { "bench", ObjectKinds.SEAT },
    { "seat", ObjectKinds.SEAT },
    { "bed", ObjectKinds.BED }, { "crib", ObjectKinds.BED }, { "mattress", ObjectKinds.BED },
    { "bookcase", ObjectKinds.SHELF }, { "bookshel", ObjectKinds.SHELF }, { "shel", ObjectKinds.SHELF },
    { "rack", ObjectKinds.SHELF },
    { "fridge", ObjectKinds.TALL }, { "freezer", ObjectKinds.TALL }, { "wardrobe", ObjectKinds.TALL },
    { "locker", ObjectKinds.TALL }, { "closet", ObjectKinds.TALL }, { "vending", ObjectKinds.TALL },
    { "stove", ObjectKinds.APPLIANCE }, { "oven", ObjectKinds.APPLIANCE }, { "washer", ObjectKinds.APPLIANCE },
    { "dryer", ObjectKinds.APPLIANCE }, { "dishwasher", ObjectKinds.APPLIANCE },
    { "counter", ObjectKinds.COUNTER }, { "dresser", ObjectKinds.COUNTER }, { "cabinet", ObjectKinds.COUNTER },
    { "drawer", ObjectKinds.COUNTER },
    { "toilet", ObjectKinds.FIXTURE }, { "sink", ObjectKinds.FIXTURE }, { "bath", ObjectKinds.FIXTURE },
    { "shower", ObjectKinds.FIXTURE }, { "urinal", ObjectKinds.FIXTURE },
    { "crate", ObjectKinds.CRATE }, { "barrel", ObjectKinds.CRATE }, { "bin", ObjectKinds.CRATE },
    { "box", ObjectKinds.CRATE }, { "garbage", ObjectKinds.CRATE }, { "trash", ObjectKinds.CRATE },
}

local function fromName(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local lower = string.lower(name)
    for i = 1, #KEYWORDS do
        if string.find(lower, KEYWORDS[i][1], 1, true) then
            return KEYWORDS[i][2]
        end
    end
    return nil
end

---@param customName string|nil the tile's CustomName property
---@param groupName string|nil the tile's GroupName property
---@param containerType string|nil the tile's container property
---@return string|nil a category, or nil when the names tell nothing
function ObjectKinds.categoryOf(customName, groupName, containerType)
    return fromName(customName) or fromName(groupName) or fromName(containerType)
end

-- Finer kinds the echo draws differently within a category (EchoSolids): only a stove shows burners on its top.
-- Never remembered: memory keeps categories (MemoryMap codes are only appended).
local function stoveIn(name)
    if type(name) ~= "string" or name == "" then
        return false
    end
    local lower = string.lower(name)
    if string.find(lower, "microwave", 1, true) then
        return false
    end
    return string.find(lower, "stove", 1, true) ~= nil or string.find(lower, "oven", 1, true) ~= nil
end

---@param customName string|nil the tile's CustomName property
---@param groupName string|nil the tile's GroupName property
---@return string|nil "stove", or nil
function ObjectKinds.detailOf(customName, groupName)
    if stoveIn(customName) or stoveIn(groupName) then
        return "stove"
    end
    return nil
end

---@return table the shape of a category, or nil
function ObjectKinds.shape(category)
    return category and ObjectKinds.SHAPES[category] or nil
end

return ObjectKinds
