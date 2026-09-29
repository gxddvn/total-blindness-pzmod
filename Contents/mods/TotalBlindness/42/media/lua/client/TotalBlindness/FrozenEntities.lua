---Frozen characters of a player's last two snapshots (spec v2 §9–10, §27, §65–66). Each character a pulse
---reached (zombie, animal, another player) is shown as a figure (FigurePool) where it stood and facing where it
---faced. The real character keeps moving; the figure never follows it. Figures of the latest pulse appear as
---its front reaches them; beyond that front the previous pulse's figures stay until the new front passes them
---(the sweep, Pulse.sweep), and all disappear as their snapshot fades.
local FigurePool = require("TotalBlindness/FigurePool")

local FrozenEntities = {}

local POOL_SIZE = 12
local VISIBLE_FROM = 0.15 -- snapshot visibility below which the figures are hidden

---playerIndex -> { pools = { FigurePool, FigurePool }, current = 1 or 2 }; the other pool holds the previous
---snapshot's figures.
local players = {}

local function stateFor(playerIndex)
    local state = players[playerIndex]
    if state == nil then
        state = { pools = { FigurePool.new(playerIndex), FigurePool.new(playerIndex) }, current = 1 }
        players[playerIndex] = state
    end
    return state
end

---The latest snapshot's characters take over the older of the two pools; they stay hidden until its wave
---reaches them. The other pool keeps the previous snapshot's figures.
---@param snapshot table from EcholocationScan.capture
function FrozenEntities.show(playerIndex, snapshot)
    local state = stateFor(playerIndex)
    state.current = 3 - state.current
    local pool = state.pools[state.current]
    local entities = snapshot.entities
    local count = math.min(#entities, POOL_SIZE)
    for i = 1, count do
        pool:assign(i, entities[i])
    end
    for i = count + 1, pool:count() do
        pool:release(i)
    end
end

---Shows a pool's figures up to `to` from where their snapshot was taken; with `sweptView`, only those the new
---front has not reached yet, measured from the new pulse's origin (the player may have moved between pulses).
local function showWithin(pool, visibility, to, sweptView)
    local visible = visibility >= VISIBLE_FROM
    for i = 1, pool:count() do
        local entity = pool:figure(i)
        local shown = visible and entity ~= nil and entity.dist <= to
        if shown and sweptView ~= nil then
            local dx, dy = entity.x - sweptView.originX, entity.y - sweptView.originY
            shown = dx * dx + dy * dy > sweptView.currentFront * sweptView.currentFront
        end
        pool:setShown(i, shown)
    end
end

---Runs every frame: the latest pulse's figures within its front, the previous pulse's figures beyond it.
---@param view table from Pulse.sweep
function FrozenEntities.update(playerIndex, view)
    local state = players[playerIndex]
    if state == nil then
        return
    end
    showWithin(state.pools[state.current], view.currentVisibility, view.currentFront, nil)
    showWithin(state.pools[3 - state.current], view.previousVisibility, view.previousFront, view)
end

---Hides everything for the player but keeps the models for the next snapshot (blindness lost).
function FrozenEntities.clear(playerIndex)
    local state = players[playerIndex]
    if state ~= nil then
        state.pools[1]:releaseAll()
        state.pools[2]:releaseAll()
    end
end

---Removes the player's models from the UI entirely (death, new character, loaded save).
function FrozenEntities.reset(playerIndex)
    local state = players[playerIndex]
    if state ~= nil then
        state.pools[1]:destroy()
        state.pools[2]:destroy()
        players[playerIndex] = nil
    end
end

return FrozenEntities
