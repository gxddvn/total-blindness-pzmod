---Shows the blind player's own character on top of the darkness (design D4: your own body is the only
---thing you see). It is a UI model (ISUI3DModel, the component vanilla uses for avatars) dressed like the
---player and drawn in isometric view at the player's screen position. It faces the same way and follows
---movement with idle, walk or run. It is only a picture: mouse clicks pass through to the world.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")

local PlayerAvatar = {}

---playerIndex -> { panel, player, dir, state, width, height }
local avatars = {}

---@param player IsoPlayer
---@return string state of the player-avatar anim set
local function movementState(player)
    if not player:isPlayerMoving() then
        return "idle"
    end
    if player:isRunning() or player:isSprinting() then
        return "run"
    end
    return "walk"
end

---Places the panel so the model stands where the real character is. Runs every UI frame.
local function layout(entry, playerIndex)
    local player = entry.player
    local settings = Config.avatar
    local x, y, z = player:getX(), player:getY(), player:getZ()
    -- Absolute screen coordinates: this panel is top-level (vanilla ISBaseIcon subtracts the viewport
    -- origin only because its parent sits there).
    local footX = isoToScreenX(playerIndex, x, y, z)
    local footY = isoToScreenY(playerIndex, x, y, z)
    local levelHeight = footY - isoToScreenY(playerIndex, x, y, z + 1)
    local height = math.max(8, math.floor(levelHeight * settings.panelLevels))
    local width = math.floor(height * settings.panelAspect)
    if width ~= entry.width or height ~= entry.height then
        entry.panel:setWidth(width)
        entry.panel:setHeight(height)
        entry.width, entry.height = width, height
    end
    entry.panel:setX(footX - width / 2)
    entry.panel:setY(footY - height * settings.feetAt)

    local dir = player:getDir()
    if dir ~= entry.dir then
        entry.panel:setDirection(dir)
        entry.dir = dir
    end
    local state = movementState(player)
    if state ~= entry.state then
        entry.panel:setState(state)
        entry.state = state
    end
end

local function ignoreMouse()
    return false
end

local function create(playerIndex, player)
    local panel = ISUI3DModel:new(0, 0, 1, 1)
    panel:initialise()
    -- Never capture the mouse (vanilla's avatar rotates on drag).
    panel.onMouseDown = ignoreMouse
    panel.onMouseUp = ignoreMouse
    panel.onMouseMove = ignoreMouse
    panel.onMouseMoveOutside = ignoreMouse
    local entry = { panel = panel, player = player }
    panel.prerender = function(self)
        if getSpecificPlayer(playerIndex) ~= entry.player then
            self:setVisible(false) -- left the game or respawned; update/onPlayerCreated removes it
            return
        end
        layout(entry, playerIndex)
        ISUI3DModel.prerender(self)
    end
    panel:addToUIManager()
    -- After addToUIManager: ISUI3DModel:instantiate does not apply a flag set before the Java object exists.
    panel:setWantMouseEvents(false)
    panel:setIsometric(true)
    panel:setCharacter(player)
    panel:setZoom(Config.avatar.modelZoom)
    panel:backMost()
    avatars[playerIndex] = entry
    Log.info("avatar on for player " .. tostring(playerIndex))
end

local function remove(playerIndex)
    local entry = avatars[playerIndex]
    if entry then
        entry.panel:removeFromUIManager()
        avatars[playerIndex] = nil
        Log.info("avatar off for player " .. tostring(playerIndex))
    end
end

---Runs on every player update: the avatar exists exactly while the player is blind.
---@param player IsoPlayer
function PlayerAvatar.update(player)
    local playerIndex = player:getPlayerNum()
    local entry = avatars[playerIndex]
    if BlindnessManager.isActive(player) then
        if entry == nil or entry.player ~= player then
            remove(playerIndex)
            create(playerIndex, player)
        end
    elseif entry then
        remove(playerIndex)
    end
end

---@param playerIndex integer
function PlayerAvatar.onPlayerCreated(playerIndex)
    remove(playerIndex)
end

---@param player IsoPlayer
function PlayerAvatar.onPlayerDeath(player)
    remove(player:getPlayerNum())
end

---Copies the new outfit onto the avatar.
---@param character IsoGameCharacter
function PlayerAvatar.onClothingUpdated(character)
    for _, entry in pairs(avatars) do
        if entry.player == character then
            entry.panel:setCharacter(character)
        end
    end
end

-- Debug-only (-debug) live calibration. Hold Shift and press 9 / 0 for size, ; / ' to move the feet up
-- or down, and , / . for model zoom (keys unused by vanilla bindings). Each press logs the values for
-- Config.avatar.
local CALIBRATION = {
    [Keyboard.KEY_9] = { "panelLevels", -0.05 },
    [Keyboard.KEY_0] = { "panelLevels", 0.05 },
    [Keyboard.KEY_SEMICOLON] = { "feetAt", -0.02 },
    [Keyboard.KEY_APOSTROPHE] = { "feetAt", 0.02 },
    [Keyboard.KEY_COMMA] = { "modelZoom", -0.5 },
    [Keyboard.KEY_PERIOD] = { "modelZoom", 0.5 },
}

---@param key integer
function PlayerAvatar.onKeyPressed(key)
    local step = CALIBRATION[key]
    if step == nil or not isDebugEnabled() or not isShiftKeyDown() or next(avatars) == nil then
        return
    end
    local settings = Config.avatar
    settings[step[1]] = settings[step[1]] + step[2]
    for _, entry in pairs(avatars) do
        entry.panel:setZoom(settings.modelZoom)
    end
    Log.info(string.format("avatar calibration: panelLevels = %.2f, feetAt = %.2f, modelZoom = %.1f",
        settings.panelLevels, settings.feetAt, settings.modelZoom))
end

return PlayerAvatar
