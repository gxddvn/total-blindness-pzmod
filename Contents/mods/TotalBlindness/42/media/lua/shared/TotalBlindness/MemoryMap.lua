---A character's spatial memory (spec v2 §28–38): what they have learned about the layout of places, stored
---as abstract structure, never as a picture (§33). Pure Lua: no game calls. Everything lives in one plain
---table (`data`) that the game saves with the character (SpatialMemory keeps it in the player's modData).
---Layers, per floor level, in chunks of CHUNK × CHUNK squares:
---  * edges: walls, doors, windows and fences, each on the north or the west side of a square;
---  * objects: furniture by kind (a table, a seat facing south), trees and stairs by their part of the flight;
---  * routes: squares the character walked on;
---  * roads: road squares walked on or scanned close by.
---Each entry has a familiarity 0..1. Every observation adds a share of what is still unknown, so memory
---grows gradually and never jumps to certainty (§32, §34). An observation that contradicts an entry (a wall
---that is gone) weakens it. Small items never get here (§30): only what a scan reports as structure does.
local MemoryMap = {}
MemoryMap.__index = MemoryMap

MemoryMap.VERSION = 1
MemoryMap.CHUNK = 10

MemoryMap.EDGES = "e"
MemoryMap.OBJECTS = "o"
MemoryMap.ROUTES = "r"
MemoryMap.ROADS = "d"

-- Edge and object values keep their kind in the integer part and the familiarity in the fraction. Saved memories
-- hold these codes (a kind's position in its list), so a new kind is only ever added at the END of its list: never
-- reordered, inserted or removed. tests/lua/test_memory_map.lua pins every code.
MemoryMap.EDGE_KINDS = { "wall", "door", "window", "fence" }
MemoryMap.OBJECT_KINDS = {
    "object", "tree", "stairs",                                               -- 1-3, spec v2
    "table", "seat", "couch", "bed", "counter", "tall", "shelf", "appliance", -- 4-11, spec v3: furniture by kind
    "fixture", "crate",                                                       -- 12-13
    "seat:N", "seat:S", "seat:E", "seat:W",                                   -- 14-17, with the way they face
    "couch:N", "couch:S", "couch:E", "couch:W",                               -- 18-21
    "stairs:north:0", "stairs:north:1", "stairs:north:2",                     -- 22-24, with their part of the flight
    "stairs:west:0", "stairs:west:1", "stairs:west:2",                        -- 25-27
    "pole", "bush", "rock", "grave",                                          -- 28-31, design D16 (trash: never)
}

---What an object kind is, for drawing it again (objectParts): { base = "box" | "tree" | "stairs", category, facing,
---stairs, piece }, read from its name: "object", "tree", "stairs" (remembered before stairs kept their direction),
---a furniture category, "category:facing" or "stairs:direction:piece".
local OBJECT_PARTS = {}
for _, kind in ipairs(MemoryMap.OBJECT_KINDS) do
    local base, a, b = string.match(kind, "^([^:]+):?([^:]*):?([^:]*)$")
    if base == "tree" then
        OBJECT_PARTS[kind] = { base = "tree" }
    elseif base == "stairs" then
        OBJECT_PARTS[kind] = { base = "stairs", stairs = a ~= "" and a or nil, piece = tonumber(b) }
    elseif base == "object" then
        OBJECT_PARTS[kind] = { base = "box" }
    else
        OBJECT_PARTS[kind] = { base = "box", category = base, facing = a ~= "" and a or nil }
    end
end

local CHUNK = MemoryMap.CHUNK
local MAX_FAMILIARITY = 0.999 -- keeps the kind code intact in the integer part
local FORGET_BELOW = 0.02     -- a contradicted entry this faint is removed
local PRUNE_TO = 0.85         -- a full memory is pruned to this share of its limit, so pruning stays rare
local CACHE_LIMIT = 600       -- drawings kept; beyond it the cache is emptied and rebuilt as needed

local function codes(kinds)
    local byName = {}
    for i = 1, #kinds do
        byName[kinds[i]] = i
    end
    return byName
end

local EDGE_CODE = codes(MemoryMap.EDGE_KINDS)
local OBJECT_CODE = codes(MemoryMap.OBJECT_KINDS)
local LAYERS = { MemoryMap.EDGES, MemoryMap.OBJECTS, MemoryMap.ROUTES, MemoryMap.ROADS }

---Wraps a saved memory table, or starts an empty one in it.
---@param data table the saved table (modData); filled in place
function MemoryMap.new(data)
    data.version = data.version or MemoryMap.VERSION
    data.chunks = data.chunks or {}
    data.count = data.count or 0
    return setmetatable({ data = data, cache = {}, cached = 0, dirty = {} }, MemoryMap)
end

---@return string chunk key, integer local x, integer local y
local function locate(x, y, z)
    local cx, cy = math.floor(x / CHUNK), math.floor(y / CHUNK)
    return cx .. "," .. cy .. "," .. z, x - cx * CHUNK, y - cy * CHUNK
end

function MemoryMap.chunkKey(cx, cy, z)
    return cx .. "," .. cy .. "," .. z
end

---A number for a chunk, for the drawing cache: no strings built per frame. Chunk coordinates stay below
---4096 (40 960 squares) and floors within -32..31.
local function chunkId(cx, cy, z)
    return (cx * 4096 + cy) * 64 + (z + 32)
end

local function squareIndex(lx, ly)
    return lx + ly * CHUNK
end

local function edgeIndex(lx, ly, vertical)
    return squareIndex(lx, ly) * 2 + (vertical and 1 or 0)
end

local function split(value)
    local code = math.floor(value)
    return code, value - code
end

-- The game's Lua has no next(): neither Kahlua's BaseLib and TableLib nor the game's stdlib.lua define it [bytecode].
local function isEmpty(t)
    for _ in pairs(t) do
        return false
    end
    return true
end

---Marks a chunk (and, for squares on its border, the chunks next to it) as changed for the render cache.
function MemoryMap:touch(x, y, z, lx, ly)
    local cx, cy = math.floor(x / CHUNK), math.floor(y / CHUNK)
    if lx == 0 or ly == 0 or lx == CHUNK - 1 or ly == CHUNK - 1 then
        for dx = -1, 1 do
            for dy = -1, 1 do
                self.dirty[chunkId(cx + dx, cy + dy, z)] = true
            end
        end
    else
        self.dirty[chunkId(cx, cy, z)] = true
    end
end

---Forgets every cached drawing (after pruning, or when the cache is full).
function MemoryMap:clearCache()
    self.cache, self.cached, self.dirty = {}, 0, {}
end

---@return table|nil the layer table of a chunk, created when asked to
function MemoryMap:layer(name, key, create)
    local chunk = self.data.chunks[key]
    if chunk == nil then
        if not create then
            return nil
        end
        chunk = {}
        self.data.chunks[key] = chunk
    end
    local layer = chunk[name]
    if layer == nil and create then
        layer = {}
        chunk[name] = layer
    end
    return layer
end

---Adds `gain` of what is still unknown to an entry, creating it; code is the kind (0 for squares).
local function grow(self, name, key, index, code, gain)
    local layer = self:layer(name, key, true)
    local value = layer[index]
    local familiarity = 0
    if value == nil then
        self.data.count = self.data.count + 1
    else
        local _, known = split(value)
        familiarity = known
    end
    familiarity = math.min(MAX_FAMILIARITY, familiarity + gain * (1 - familiarity))
    layer[index] = code + familiarity
    return familiarity
end

---Weakens an entry to `factor` of its familiarity; removes it when that leaves almost nothing.
local function weaken(self, name, key, index, factor)
    local layer = self:layer(name, key, false)
    local value = layer and layer[index]
    if value == nil then
        return false
    end
    local code, familiarity = split(value)
    familiarity = familiarity * factor
    if familiarity < FORGET_BELOW then
        layer[index] = nil
        self.data.count = self.data.count - 1
        local chunk = self.data.chunks[key]
        if isEmpty(layer) then
            chunk[name] = nil
            if isEmpty(chunk) then
                self.data.chunks[key] = nil
            end
        end
    else
        layer[index] = code + familiarity
    end
    return true
end

---An edge seen by a scan. The edge on the north side of square (x, y) runs east-west (vertical = false);
---on the west side it runs north-south (vertical = true).
---@param kind string one of MemoryMap.EDGE_KINDS
---@return number the new familiarity
function MemoryMap:observeEdge(x, y, z, vertical, kind, gain)
    local key, lx, ly = locate(x, y, z)
    self:touch(x, y, z, lx, ly)
    return grow(self, MemoryMap.EDGES, key, edgeIndex(lx, ly, vertical), EDGE_CODE[kind] or 1, gain)
end

---@param kind string one of MemoryMap.OBJECT_KINDS
function MemoryMap:observeObject(x, y, z, kind, gain)
    local key, lx, ly = locate(x, y, z)
    self:touch(x, y, z, lx, ly)
    return grow(self, MemoryMap.OBJECTS, key, squareIndex(lx, ly), OBJECT_CODE[kind] or 1, gain)
end

---A square walked on (ROUTES) or known as road (ROADS).
function MemoryMap:observeSquare(layer, x, y, z, gain)
    local key, lx, ly = locate(x, y, z)
    self:touch(x, y, z, lx, ly)
    return grow(self, layer, key, squareIndex(lx, ly), 0, gain)
end

---Pure: the object kind to remember for what a scan found (OBJECT_KINDS): a tree; stairs with their direction and
---part of the flight; furniture by its category, a seat or couch with the way it faces; otherwise "object".
---@param scanned string "object", "tree" or "stairs"
function MemoryMap.objectKindFor(scanned, category, facing, stairs, piece)
    if scanned == "tree" then
        return "tree"
    elseif scanned == "stairs" then
        local kind = stairs ~= nil and piece ~= nil and ("stairs:" .. stairs .. ":" .. piece) or nil
        return (kind ~= nil and OBJECT_CODE[kind] ~= nil) and kind or "stairs"
    elseif category ~= nil then
        local faced = facing ~= nil and (category .. ":" .. facing) or nil
        if faced ~= nil and OBJECT_CODE[faced] ~= nil then
            return faced
        elseif OBJECT_CODE[category] ~= nil then
            return category
        end
    end
    return "object"
end

---Pure: what a remembered object kind says, for drawing it: { base = "box" | "tree" | "stairs", category, facing,
---stairs, piece }; nil for a kind this version does not know.
function MemoryMap.objectParts(kind)
    return OBJECT_PARTS[kind]
end

---A scan passed where memory has an edge: it is no longer there as remembered.
---@return boolean whether there was one
function MemoryMap:contradictEdge(x, y, z, vertical, factor)
    local key, lx, ly = locate(x, y, z)
    local found = weaken(self, MemoryMap.EDGES, key, edgeIndex(lx, ly, vertical), factor)
    if found then
        self:touch(x, y, z, lx, ly)
    end
    return found
end

function MemoryMap:contradictObject(x, y, z, factor)
    local key, lx, ly = locate(x, y, z)
    local found = weaken(self, MemoryMap.OBJECTS, key, squareIndex(lx, ly), factor)
    if found then
        self:touch(x, y, z, lx, ly)
    end
    return found
end

---@return string|nil kind, number familiarity
function MemoryMap:edge(x, y, z, vertical)
    local key, lx, ly = locate(x, y, z)
    local layer = self:layer(MemoryMap.EDGES, key, false)
    local value = layer and layer[edgeIndex(lx, ly, vertical)]
    if value == nil then
        return nil, 0
    end
    local code, familiarity = split(value)
    return MemoryMap.EDGE_KINDS[code], familiarity
end

---@return string|nil kind, number familiarity
function MemoryMap:object(x, y, z)
    local key, lx, ly = locate(x, y, z)
    local layer = self:layer(MemoryMap.OBJECTS, key, false)
    local value = layer and layer[squareIndex(lx, ly)]
    if value == nil then
        return nil, 0
    end
    local code, familiarity = split(value)
    return MemoryMap.OBJECT_KINDS[code], familiarity
end

---@return number familiarity of a ROUTES or ROADS square, 0 when unknown
function MemoryMap:square(layer, x, y, z)
    local key, lx, ly = locate(x, y, z)
    local entries = self:layer(layer, key, false)
    local value = entries and entries[squareIndex(lx, ly)]
    if value == nil then
        return 0
    end
    local _, familiarity = split(value)
    return familiarity
end

---@return integer entries stored
function MemoryMap:count()
    return self.data.count
end

local function lessFamiliar(a, b)
    return a[1] < b[1]
end

---Keeps memory within maxEntries: when it is over, forgets the least familiar entries down to PRUNE_TO of the
---limit, so a full memory is pruned once in a long while, not after every pulse.
---@return integer entries forgotten
function MemoryMap:prune(maxEntries)
    if self.data.count <= maxEntries then
        return 0
    end
    local all = {}
    for key, chunk in pairs(self.data.chunks) do
        for _, name in ipairs(LAYERS) do
            local layer = chunk[name]
            if layer ~= nil then
                for index, value in pairs(layer) do
                    local _, familiarity = split(value)
                    all[#all + 1] = { familiarity, key, name, index }
                end
            end
        end
    end
    table.sort(all, lessFamiliar)
    local keep = math.floor(maxEntries * PRUNE_TO)
    local remove = math.max(0, #all - keep)
    local chunks = self.data.chunks
    for i = 1, remove do
        local entry = all[i]
        chunks[entry[2]][entry[3]][entry[4]] = nil
    end
    -- Drop layers and chunks left empty (collected first: no removal while traversing).
    local emptied = {}
    for key, chunk in pairs(chunks) do
        emptied[#emptied + 1] = key
    end
    for i = 1, #emptied do
        local key = emptied[i]
        local chunk = chunks[key]
        for _, name in ipairs(LAYERS) do
            if chunk[name] ~= nil and isEmpty(chunk[name]) then
                chunk[name] = nil
            end
        end
        if isEmpty(chunk) then
            chunks[key] = nil
        end
    end
    self.data.count = #all - remove
    self:clearCache()
    return remove
end

---Forgetting (spec v2 §70): every entry keeps `keep` of its familiarity; what falls below FORGET_BELOW is
---forgotten. What the character meets again grows back, so only places left alone fade.
---@param keep number 0..1
---@return integer entries forgotten
function MemoryMap:decay(keep)
    local chunks = self.data.chunks
    local keys, forgotten = {}, 0
    for key in pairs(chunks) do
        keys[#keys + 1] = key
    end
    for i = 1, #keys do
        local chunk = chunks[keys[i]]
        for _, name in ipairs(LAYERS) do
            local layer = chunk[name]
            if layer ~= nil then
                local indices = {}
                for index in pairs(layer) do
                    indices[#indices + 1] = index
                end
                for j = 1, #indices do
                    local code, familiarity = split(layer[indices[j]])
                    familiarity = familiarity * keep
                    if familiarity < FORGET_BELOW then
                        layer[indices[j]] = nil
                        forgotten = forgotten + 1
                    else
                        layer[indices[j]] = code + familiarity
                    end
                end
                if isEmpty(layer) then
                    chunk[name] = nil
                end
            end
        end
        if isEmpty(chunk) then
            chunks[keys[i]] = nil
        end
    end
    self.data.count = self.data.count - forgotten
    self:clearCache()
    return forgotten
end

-- Drawing data ------------------------------------------------------------------------------------

---Familiarity bands: neighbouring edges merge into one line when kind and band agree.
local BANDS = 4

local function band(familiarity)
    return math.min(BANDS - 1, math.floor(familiarity * BANDS))
end

local function bandFamiliarity(level)
    return (level + 0.5) / BANDS
end

---Whether a remembered edge of `code` at least as familiar as `minFamiliarity` lies at (x, y) on the given side.
local function edgeHere(self, x, y, z, vertical, code, minFamiliarity)
    local kind, familiarity = self:edge(x, y, z, vertical)
    return kind ~= nil and EDGE_CODE[kind] == code and familiarity >= minFamiliarity
end

---Merges runs of same-kind, same-band edges along one line. Each run says whether the same kind goes on beyond its
---start and its end (into the next chunk, or in another familiarity band), so it is drawn as one wall.
local function mergeEdges(self, layer, cx, cy, z, minFamiliarity, out)
    local ox, oy = cx * CHUNK, cy * CHUNK
    for vertical = 0, 1 do
        for line = 0, CHUNK - 1 do
            local runStart, runCode, runBand
            for step = 0, CHUNK do
                local lx, ly
                if vertical == 1 then
                    lx, ly = line, step
                else
                    lx, ly = step, line
                end
                local value = step < CHUNK and layer[edgeIndex(lx, ly, vertical == 1)] or nil
                local code, level
                if value ~= nil then
                    local familiarity
                    code, familiarity = split(value)
                    if familiarity >= minFamiliarity then
                        level = band(familiarity)
                    else
                        code = nil
                    end
                end
                if runStart ~= nil and (code ~= runCode or level ~= runBand) then
                    local kind, familiarity = MemoryMap.EDGE_KINDS[runCode], bandFamiliarity(runBand)
                    local isVertical = vertical == 1
                    local before, after
                    if isVertical then
                        before = edgeHere(self, ox + line, oy + runStart - 1, z, true, runCode, minFamiliarity)
                        after = edgeHere(self, ox + line, oy + step, z, true, runCode, minFamiliarity)
                        out[#out + 1] = { ox + line, oy + runStart, ox + line, oy + step, z, kind, familiarity, before,
                            after }
                    else
                        before = edgeHere(self, ox + runStart - 1, oy + line, z, false, runCode, minFamiliarity)
                        after = edgeHere(self, ox + step, oy + line, z, false, runCode, minFamiliarity)
                        out[#out + 1] = { ox + runStart, oy + line, ox + step, oy + line, z, kind, familiarity, before,
                            after }
                    end
                    runStart = nil
                end
                if code ~= nil and runStart == nil then
                    runStart, runCode, runBand = step, code, level
                end
            end
        end
    end
end

-- Neighbours a walked square connects to; each pair is drawn once.
local LINKS = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { -1, 1 } }

-- Remembered edges a path cannot cross (a door can be walked through).
local BLOCKING = { wall = true, window = true, fence = true }

local function blocked(self, x, y, z, vertical, minFamiliarity)
    local kind, familiarity = self:edge(x, y, z, vertical)
    return kind ~= nil and BLOCKING[kind] == true and familiarity >= minFamiliarity
end

---Whether remembered square (x, y) joins the square one step (dx, dy) away (east, south or a diagonal
---south) into a path. Paths never cross a remembered wall, window or fence. A diagonal is drawn only when no
---two-step path around its corner is remembered, and not past a remembered edge at that corner.
function MemoryMap:linked(layerName, x, y, dx, dy, z, minFamiliarity)
    if self:square(layerName, x + dx, y + dy, z) < minFamiliarity then
        return false
    end
    if dy == 0 then
        return not blocked(self, x + 1, y, z, true, minFamiliarity)
    elseif dx == 0 then
        return not blocked(self, x, y + 1, z, false, minFamiliarity)
    end
    if self:square(layerName, x + dx, y, z) >= minFamiliarity or self:square(layerName, x, y + 1, z) >= minFamiliarity then
        return false
    end
    local cornerX, cornerY = dx > 0 and x + 1 or x, y + 1
    return not (blocked(self, cornerX, y, z, true, minFamiliarity) or blocked(self, cornerX, cornerY, z, true, minFamiliarity)
        or blocked(self, cornerX - 1, cornerY, z, false, minFamiliarity) or blocked(self, cornerX, cornerY, z, false, minFamiliarity))
end

-- Squares that could link into (x, y): west, north, north-west and north-east, with the step towards it.
local INCOMING = { { -1, 0, 1, 0 }, { 0, -1, 0, 1 }, { -1, -1, 1, 1 }, { 1, -1, -1, 1 } }

---Lines between the centres of remembered squares that join into paths (see linked).
function MemoryMap:links(layerName, entries, cx, cy, z, minFamiliarity, out)
    local ox, oy = cx * CHUNK, cy * CHUNK
    for index, value in pairs(entries) do
        local _, familiarity = split(value)
        if familiarity >= minFamiliarity then
            local x, y = ox + index % CHUNK, oy + math.floor(index / CHUNK)
            local linked = false
            for i = 1, #LINKS do
                local dx, dy = LINKS[i][1], LINKS[i][2]
                if self:linked(layerName, x, y, dx, dy, z, minFamiliarity) then
                    local other = self:square(layerName, x + dx, y + dy, z)
                    out[#out + 1] = { x + 0.5, y + 0.5, x + dx + 0.5, y + dy + 0.5, z, math.min(familiarity, other) }
                    linked = true
                end
            end
            if not linked then
                for i = 1, #INCOMING do
                    local from = INCOMING[i]
                    local fx, fy = x + from[1], y + from[2]
                    if self:square(layerName, fx, fy, z) >= minFamiliarity
                        and self:linked(layerName, fx, fy, from[3], from[4], z, minFamiliarity) then
                        linked = true
                        break
                    end
                end
            end
            if not linked then
                -- A lone square: a short mark so it still shows.
                out[#out + 1] = { x + 0.35, y + 0.5, x + 0.65, y + 0.5, z, familiarity }
            end
        end
    end
end

-- The drawing of a chunk with nothing in it, shared (never modified).
local EMPTY = { edges = {}, objects = {}, routes = {}, roads = {} }

---What to draw for one chunk: merged edge lines, objects and path links, cached until the chunk changes.
---@return table { edges = { {x1, y1, x2, y2, z, kind, f, goesOnBefore, goesOnAfter} },
---  objects = { {x, y, z, kind, f} },
---  routes = { {x1, y1, x2, y2, z, f} }, roads = { ... } }
function MemoryMap:drawing(cx, cy, z, minFamiliarity)
    local id = chunkId(cx, cy, z)
    local cached = self.cache[id]
    if cached ~= nil and not self.dirty[id] then
        return cached
    end
    if cached == nil and self.cached >= CACHE_LIMIT then
        self:clearCache()
    end
    local result = EMPTY
    local chunk = self.data.chunks[MemoryMap.chunkKey(cx, cy, z)]
    if chunk ~= nil then
        result = { edges = {}, objects = {}, routes = {}, roads = {} }
        if chunk[MemoryMap.EDGES] ~= nil then
            mergeEdges(self, chunk[MemoryMap.EDGES], cx, cy, z, minFamiliarity, result.edges)
        end
        local objects = chunk[MemoryMap.OBJECTS]
        if objects ~= nil then
            for index, value in pairs(objects) do
                local code, familiarity = split(value)
                if familiarity >= minFamiliarity then
                    result.objects[#result.objects + 1] = { cx * CHUNK + index % CHUNK, cy * CHUNK + math.floor(index / CHUNK),
                        z, MemoryMap.OBJECT_KINDS[code], familiarity }
                end
            end
        end
        if chunk[MemoryMap.ROUTES] ~= nil then
            self:links(MemoryMap.ROUTES, chunk[MemoryMap.ROUTES], cx, cy, z, minFamiliarity, result.routes)
        end
        if chunk[MemoryMap.ROADS] ~= nil then
            self:links(MemoryMap.ROADS, chunk[MemoryMap.ROADS], cx, cy, z, minFamiliarity, result.roads)
        end
    end
    if self.cache[id] == nil then
        self.cached = self.cached + 1
    end
    self.cache[id] = result
    self.dirty[id] = nil
    return result
end

return MemoryMap
