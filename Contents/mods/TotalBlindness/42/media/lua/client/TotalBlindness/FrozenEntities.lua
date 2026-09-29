---Frozen characters of a player's latest snapshot (spec v2 §9–10, §27, §65). Each character a pulse reached
---(zombie, animal, another player) is shown as a figure (FigurePool) where it stood and facing where it faced.
---The real character keeps moving; the figure never follows it. Figures appear when the wave front reaches
---them and disappear when the snapshot has faded.
local FigurePool = require("TotalBlindness/FigurePool")

local FrozenEntities = {}

local POOL_SIZE = 12
local VISIBLE_FROM = 0.15 -- snapshot visibility below which the figures are hidden

---playerIndex -> FigurePool
local pools = {}

---Assigns the snapshot's characters to figures. They stay hidden until the wave reaches them.
---@param snapshot table from EcholocationScan.capture
function FrozenEntities.show(playerIndex, snapshot)
    local pool = pools[playerIndex]
    if pool == nil then
        pool = FigurePool.new(playerIndex)
        pools[playerIndex] = pool
    end
    local entities = snapshot.entities
    local count = math.min(#entities, POOL_SIZE)
    for i = 1, count do
        pool:assign(i, entities[i])
    end
    for i = count + 1, pool:count() do
        pool:release(i)
    end
end

---Runs every frame: shows the figures the front has reached while the snapshot is visible enough.
---@param front number current front radius (tiles)
---@param visibility number 0..1
function FrozenEntities.update(playerIndex, front, visibility)
    local pool = pools[playerIndex]
    if pool == nil then
        return
    end
    for i = 1, pool:count() do
        local entity = pool:figure(i)
        pool:setShown(i, entity ~= nil and visibility >= VISIBLE_FROM and entity.dist <= front)
    end
end

---Hides everything for the player but keeps the models for the next snapshot (blindness lost).
function FrozenEntities.clear(playerIndex)
    local pool = pools[playerIndex]
    if pool ~= nil then
        pool:releaseAll()
    end
end

---Removes the player's models from the UI entirely (death, new character, loaded save).
function FrozenEntities.reset(playerIndex)
    local pool = pools[playerIndex]
    if pool ~= nil then
        pool:destroy()
        pools[playerIndex] = nil
    end
end

return FrozenEntities
