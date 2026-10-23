---What a detected piece of furniture is (spec v3): its echolocation shape is a simplified outlined volume, and
---memory keeps "a table at X/Y", not a picture. The game names furniture in its tile properties: CustomName and
---GroupName (e.g. "Oak Round Table", "Chair", "Fridge"; vanilla reads them, e.g. ISMoveableSpriteProps) and, for
---containers, the container type ("counter", "wardrobe", "crate"). What stands outside often has no name the
---furniture's words know, or none at all (design D16): poles, bushes and stones are told by the tile's flags too
---(GeometryScanner reads them), trash lying on the ground by its name, a bin by its IsTrashCan. Pure Lua: no game calls.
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
ObjectKinds.POLE = "pole"           -- a thin post: a street lamp or a pylon (tall), a sign, a parking meter (design D16)
ObjectKinds.BUSH = "bush"           -- a bush or a hedge: a crown on the ground, low or tall
ObjectKinds.ROCK = "rock"           -- a stone: a rounded lump over all the tiles a boulder takes, or a flat one
ObjectKinds.LITTER = "litter"       -- trash lying on the ground: a low pile, never remembered
ObjectKinds.GRAVE = "grave"         -- a gravestone: a low upright slab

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
    pole = { height = 1.6, inset = 0.44 },
    bush = { height = 0.55, inset = 0.1 },
    rock = { height = 0.4, inset = 0.05 },
    litter = { height = 0.08, inset = 0.2 },
    grave = { height = 0.45, inset = 0.2 },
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

-- Whether the character at i of `text` (lower case) is a letter; none there is not.
local function letterAt(text, i)
    local b = string.byte(text, i)
    return b ~= nil and b >= 97 and b <= 122
end

-- A whole word of `text` (lower case): "post" is in "fence post", not in "poster".
local function hasWord(text, word)
    local from = 1
    while true do
        local i, j = string.find(text, word, from, true)
        if i == nil then
            return false
        end
        if (i == 1 or not letterAt(text, i - 1)) and not letterAt(text, j + 1) then
            return true
        end
        from = j + 1
    end
end

local function lower(text)
    return type(text) == "string" and string.lower(text) or ""
end

---Pure: what a tile is by its names (and IsTrashCan), or nil when they tell nothing: trash on the ground (CustomName
---"Trash": trash_01, d_trash_1) is litter, a bin is a crate whatever its name; a boulder is a rock, large or medium by
---its GroupName ("Large[1]", "Medium[2]"); a hedge or a bush is a bush, tall by its GroupName ("Tall", "Tall Corner");
---a gravestone a grave; then furniture by its words (categoryOf); a pole ("Pole", "Skull on Pole") a tall post, a post,
---a parking meter, a standpipe or a hydrant a short one. Signs need their flags (pole).
---@return string|nil category, string|nil detail (furniture: detailOf; rock: "large" or "medium"; bush: "tall" or
---  "low"; pole: "tall" or "short")
function ObjectKinds.named(customName, groupName, container, trashCan)
    local name, group = lower(customName), lower(groupName)
    if trashCan then
        return ObjectKinds.CRATE
    elseif name == "trash" then
        return ObjectKinds.LITTER
    elseif string.find(name, "boulder", 1, true) then
        return ObjectKinds.ROCK, string.find(group, "large", 1, true) and "large" or "medium"
    elseif string.find(name, "hedge", 1, true) or hasWord(name, "bush") then
        return ObjectKinds.BUSH, string.find(group, "tall", 1, true) and "tall" or "low"
    elseif string.find(name, "grave", 1, true) then
        return ObjectKinds.GRAVE
    end
    local category = ObjectKinds.categoryOf(customName) or ObjectKinds.categoryOf(nil, groupName, container)
    if category ~= nil then
        return category, ObjectKinds.detailOf(customName, groupName)
    elseif hasWord(name, "pole") then
        return ObjectKinds.POLE, "tall"
    elseif hasWord(name, "post") or hasWord(name, "meter") or string.find(name, "standpipe", 1, true)
        or string.find(name, "hydrant", 1, true) then
        return ObjectKinds.POLE, "short"
    end
    return nil
end

---Pure: whether a tile its names said nothing of is a pole, and which (design D16): "tall" for what the game gives
---a tree's collision shape (PhysicsShape Tree: street lamps, pylons, towers, pole signs), "sign" for a sign animals can be
---tied to or cars stop at (a stop sign, a street or road sign), "short" for anything else not solid that stops a car (a
---parking meter); nil for the rest, a fence or a solid thing among them.
---@param name string|nil the tile's CustomName
---@param physics string|nil its PhysicsShape
---@param stopCar boolean its StopCar
---@param attach boolean its CanAttachAnimal
---@param solid boolean whether it is solid (IsoFlagType solid or solidtrans)
---@return string|nil "tall", "sign" or "short"
function ObjectKinds.pole(name, physics, stopCar, attach, solid)
    if physics == "Tree" then
        return "tall"
    elseif hasWord(lower(name), "sign") and (stopCar or attach) then
        return "sign"
    elseif stopCar and not solid then
        return "short"
    end
    return nil
end

---Pure: whether a tile is something a car knocked down lying on the ground (damaged_objects_01: a stop sign, a meter, a
---bin), drawn as trash rather than as the pole it was.
function ObjectKinds.debris(spriteName)
    return type(spriteName) == "string" and string.sub(spriteName, 1, 16) == "damaged_objects_"
end

---Pure: whether an unnamed tile is a flat rock: the game's boulders tileset (boulders_0 .. _7), low and solid.
function ObjectKinds.flatRock(spriteName, low, solid)
    return type(spriteName) == "string" and string.sub(spriteName, 1, 9) == "boulders_" and low == true and solid == true
end

---@return table the shape of a category, or nil
function ObjectKinds.shape(category)
    return category and ObjectKinds.SHAPES[category] or nil
end

return ObjectKinds
