---Rendering spike for spec v2 (docs/v2-assessment.md §6). Three debug-only experiments decide which
---technique the v2 echolocation picture is built on. They run only with -debug, on keys vanilla leaves
---free (F7, F8, F9), and each logs what it did to console.txt.
---  F7  shader scan mode on/off (R1). While on, the echolocation key sends a pulse drawn by the mod's
---      media/shaders/screen.frag. If the mod's shader did not load, vanilla's vignette shows instead:
---      a clear circle growing over a black screen.
---  F8  one-shot tile snapshot (R2): sprites within 6 tiles are captured and redrawn frozen for 5 s with
---      IsoSprite:RenderGhostTileColor.
---  F9  hide live zombies for player 0 on/off: per-player alpha 0 (the snapshot rule needs it).
local Log = require("TotalBlindness/Log")
local Darkness = require("TotalBlindness/Darkness")
local EchoRenderer = require("TotalBlindness/EchoRenderer")
local ClickAbility = require("TotalBlindness/ClickAbility")

local Experiments = {}

local PULSE = {
    radius = 10,      -- tiles the front travels
    growMs = 700,     -- time for the front to reach the radius
    holdMs = 1500,    -- fully visible afterwards
    fadeMs = 1200,    -- then fades to black
    ringTiles = 0.6,  -- ring width, as the SearchMode gradient width
}
local GHOST_RADIUS, GHOST_MS = 6, 5000

local shaderMode = false
local pulseStart = nil
local ghost = nil
local hideZombies = false
local failed = {}

---Runs fn in pcall; the first failure of each experiment is logged, then that experiment stops.
local function guarded(name, fn, ...)
    if failed[name] then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        failed[name] = true
        Log.error("experiment " .. name .. " failed and is switched off: " .. tostring(err))
    end
end

-- F7: shader scan mode ------------------------------------------------------------------------------

local function setParam(param, value)
    local clamped = math.max(param:getMin(), math.min(param:getMax(), value))
    param:setExterior(clamped)
    param:setInterior(clamped)
end

---Writes the mod's signature (desaturation 1, darkness 1) and the pulse state into player 0's SearchMode
---override values, which become the screen shader's uniforms.
local function applyUniforms(frontTiles, visibility)
    local overlay = getSearchMode():getSearchModeForPlayer(0)
    setParam(overlay:getDesat(), 1)
    setParam(overlay:getDarkness(), 1)
    setParam(overlay:getRadius(), frontTiles)
    setParam(overlay:getBlur(), visibility)
    setParam(overlay:getGradientWidth(), PULSE.ringTiles)
end

local function setShaderMode(on)
    local searchMode = getSearchMode()
    searchMode:setOverrideSearchManager(0, true)
    searchMode:setOverride(0, on)
    searchMode:setEnabled(0, on)
    if on then
        applyUniforms(0, 0)
    end
    shaderMode = on
    pulseStart = nil
    Darkness.setSuspended(on)
    EchoRenderer.setSuspended(on)
    Log.info("experiment F7: shader scan mode " .. (on and "ON" or "OFF"))
end

local function animatePulse()
    local front, visibility = 0, 0
    if pulseStart ~= nil then
        local t = getTimestampMs() - pulseStart
        front = PULSE.radius * math.min(1, t / PULSE.growMs)
        local fadeFrom = PULSE.growMs + PULSE.holdMs
        if t <= fadeFrom then
            visibility = 1
        else
            visibility = math.max(0, 1 - (t - fadeFrom) / PULSE.fadeMs)
            if visibility <= 0 then
                pulseStart = nil
            end
        end
    end
    applyUniforms(front, visibility)
end

-- F8: tile snapshot ---------------------------------------------------------------------------------

local function captureGhost(player)
    local tiles = {}
    local cx, cy, cz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    local cell = getCell()
    for x = cx - GHOST_RADIUS, cx + GHOST_RADIUS do
        for y = cy - GHOST_RADIUS, cy + GHOST_RADIUS do
            local square = cell:getGridSquare(x, y, cz)
            if square ~= nil then
                local objects = square:getObjects()
                for i = 0, objects:size() - 1 do
                    local sprite = objects:get(i):getSprite()
                    if sprite ~= nil then
                        tiles[#tiles + 1] = { sprite, x, y, cz }
                    end
                end
            end
        end
    end
    ghost = { tiles = tiles, start = getTimestampMs(), logged = false }
    Log.info("experiment F8: captured " .. tostring(#tiles) .. " sprites within " .. tostring(GHOST_RADIUS) .. " tiles")
end

local function drawGhost()
    local now = getTimestampMs()
    local age = now - ghost.start
    if age > GHOST_MS then
        ghost = nil
        return
    end
    local alpha = 1 - age / GHOST_MS
    local tiles = ghost.tiles
    for i = 1, #tiles do
        local tile = tiles[i]
        tile[1]:RenderGhostTileColor(tile[2], tile[3], tile[4], 0.9, 0.9, 0.9, alpha)
    end
    if not ghost.logged then
        ghost.logged = true
        Log.info("experiment F8: drew " .. tostring(#tiles) .. " sprites in " .. tostring(getTimestampMs() - now) .. " ms")
    end
end

-- F9: hide live zombies -----------------------------------------------------------------------------

local function hideLiveZombies()
    local objects = getCell():getObjectListForLua()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if instanceof(object, "IsoZombie") then
            object:setAlpha(0, 0)
            object:setTargetAlpha(0, 0)
        end
    end
end

-- Event handlers -------------------------------------------------------------------------------------

---OnKeyPressed.
function Experiments.onKeyPressed(key)
    if not isDebugEnabled() then
        return
    end
    local player = getSpecificPlayer(0)
    if player == nil then
        return
    end
    if key == Keyboard.KEY_F7 then
        guarded("F7", setShaderMode, not shaderMode)
    elseif key == Keyboard.KEY_F8 then
        guarded("F8", captureGhost, player)
    elseif key == Keyboard.KEY_F9 then
        hideZombies = not hideZombies
        Log.info("experiment F9: hide live zombies " .. (hideZombies and "ON" or "OFF"))
    elseif shaderMode and key == ClickAbility.getKey() then
        pulseStart = getTimestampMs()
    end
end

---OnPlayerUpdate: keeps zombies hidden between frames.
function Experiments.update(player)
    if hideZombies and player:getPlayerNum() == 0 then
        guarded("F9", hideLiveZombies)
    end
end

---OnPreUIDraw, after the echo renderer.
function Experiments.render()
    if shaderMode then
        guarded("F7", animatePulse)
    end
    if ghost ~= nil then
        guarded("F8", drawGhost)
    end
    if hideZombies then
        guarded("F9", hideLiveZombies)
    end
end

return Experiments
