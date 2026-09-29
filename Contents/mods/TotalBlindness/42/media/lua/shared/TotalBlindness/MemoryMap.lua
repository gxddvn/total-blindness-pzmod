---A character's spatial memory (spec v2 §28–38): what they have learned about the layout of places, stored
---as abstract structure, never as a picture (§33). Pure Lua: no game calls. Everything lives in one plain
---table (`data`) that the game saves with the character (SpatialMemory keeps it in the player's modData).
---Layers, per floor level, in chunks of CHUNK × CHUNK squares:
---  * edges: walls, doors, windows and fences, each on the north or the west side of a square;
---  * objects: big furniture, trees and stairs on a square;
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

-- Edge and object values keep their kind in the integer part and the familiarity in the fraction.
MemoryMap.EDGE_KINDS = { "wall", "door", "window", "fence" }
MemoryMap.OBJECT_KINDS = { "object", "tree", "stairs" }

local CHUNK = MemoryMap.CHUNK
local MAX_FAMILIARITY = 0.999 -- keeps the kind code intact in the integer part
local FORGET_BELOW = 0.02     -- a contradicted entry this faint is removed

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
    return setmetatable({ data = data, cache = {}, dirty = {} }, MemoryMap)
end

---@return string chunk key, integer local x, integer local y
local function locate(x, y, z)
    local cx, cy = math.floor(x / CHUNK), math.floor(y / CHUNK)
    return cx .. "," .. cy .. "," .. z, x - cx * CHUNK, y - cy * CHUNK
end

function MemoryMap.chunkKey(cx, cy, z)
    return cx .. "," .. cy .. "," .. z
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

---Marks a chunk (and, for squares on its border, the chunks next to it) as changed for the render cache.
function MemoryMap:touch(key, x, y, z, lx, ly)
    self.dirty[key] = true
    if lx == 0 or ly == 0 or lx == CHUNK - 1 or ly == CHUNK - 1 then
        local cx, cy = math.floor(x / CHUNK), math.floor(y / CHUNK)
        for dx = -1, 1 do
            for dy = -1, 1 do
                self.dirty[MemoryMap.chunkKey(cx + dx, cy + dy, z)] = true
            end
        end
    end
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
    self:touch(key, x, y, z, lx, ly)
    return grow(self, MemoryMap.EDGES, key, edgeIndex(lx, ly, vertical), EDGE_CODE[kind] or 1, gain)
end

---@param kind string one of MemoryMap.OBJECT_KINDS
function MemoryMap:observeObject(x, y, z, kind, gain)
    local key, lx, ly = locate(x, y, z)
    self:touch(key, x, y, z, lx, ly)
    return grow(self, MemoryMap.OBJECTS, key, squareIndex(lx, ly), OBJECT_CODE[kind] or 1, gain)
end

---A square walked on (ROUTES) or known as road (ROADS).
function MemoryMap:observeSquare(layer, x, y, z, gain)
    local key, lx, ly = locate(x, y, z)
    self:touch(key, x, y, z, lx, ly)
    return grow(self, layer, key, squareIndex(lx, ly), 0, gain)
end

---A scan passed where memory has an edge: it is no longer there as remembered.
---@return boolean whether there was one
function MemoryMap:contradictEdge(x, y, z, vertical, factor)
    local key, lx, ly = locate(x, y, z)
    local found = weaken(self, MemoryMap.EDGES, key, edgeIndex(lx, ly, vertical), factor)
    if found then
        self:touch(key, x, y, z, lx, ly)
    end
    return found
end

function MemoryMap:contradictObject(x, y, z, factor)
    local key, lx, ly = locate(x, y, z)
    local found = weaken(self, MemoryMap.OBJECTS, key, squareIndex(lx, ly), factor)
    if found then
        self:touch(key, x, y, z, lx, ly)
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

---Keeps at most maxEntries entries by forgetting the least familiar ones.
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
    table.sort(all, function(a, b) return a[1] < b[1] end)
    local remove = #all - maxEntries
    for i = 1, remove do
        local entry = all[i]
        local chunk = self.data.chunks[entry[2]]
        chunk[entry[3]][entry[4]] = nil
        self.dirty[entry[2]] = true
    end
    self.data.count = #all - remove
    return remove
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

---Merges runs of same-kind, same-band edges along one line.
local function mergeEdges(layer, cx, cy, z, minFamiliarity, out)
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
                    if vertical == 1 then
                        out[#out + 1] = { ox + line, oy + runStart, ox + line, oy + step, z, kind, familiarity }
                    else
                        out[#out + 1] = { ox + runStart, oy + line, ox + step, oy + line, z, kind, familiarity }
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

---Lines between the centres of neighbouring remembered squares, so walked squares read as paths.
function MemoryMap:links(layerName, entries, cx, cy, z, minFamiliarity, out)
    local ox, oy = cx * CHUNK, cy * CHUNK
    for index, value in pairs(entries) do
        local _, familiarity = split(value)
        if familiarity >= minFamiliarity then
            local lx, ly = index % CHUNK, math.floor(index / CHUNK)
            local x, y = ox + lx, oy + ly
            local linked = false
            for i = 1, #LINKS do
                local nx, ny = x + LINKS[i][1], y + LINKS[i][2]
                local other = self:square(layerName, nx, ny, z)
                if other >= minFamiliarity then
                    out[#out + 1] = { x + 0.5, y + 0.5, nx + 0.5, ny + 0.5, z, math.min(familiarity, other) }
                    linked = true
                end
            end
            if not linked and self:square(layerName, x - 1, y, z) < minFamiliarity
                and self:square(layerName, x, y - 1, z) < minFamiliarity
                and self:square(layerName, x - 1, y - 1, z) < minFamiliarity
                and self:square(layerName, x + 1, y - 1, z) < minFamiliarity then
                -- A lone square: a short mark so it still shows.
                out[#out + 1] = { x + 0.35, y + 0.5, x + 0.65, y + 0.5, z, familiarity }
            end
        end
    end
end

---What to draw for one chunk: merged edge lines, objects and path links, cached until the chunk changes.
---@return table { edges = { {x1, y1, x2, y2, z, kind, f} }, objects = { {x, y, z, kind, f} },
---  routes = { {x1, y1, x2, y2, z, f} }, roads = { ... } }
function MemoryMap:drawing(cx, cy, z, minFamiliarity)
    local key = MemoryMap.chunkKey(cx, cy, z)
    local cached = self.cache[key]
    if cached ~= nil and not self.dirty[key] then
        return cached
    end
    local result = { edges = {}, objects = {}, routes = {}, roads = {} }
    local chunk = self.data.chunks[key]
    if chunk ~= nil then
        if chunk[MemoryMap.EDGES] ~= nil then
            mergeEdges(chunk[MemoryMap.EDGES], cx, cy, z, minFamiliarity, result.edges)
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
    self.cache[key] = result
    self.dirty[key] = nil
    return result
end

return MemoryMap
