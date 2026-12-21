---Where a blind player's world is drawn: holding the black, remembered structure, pulses, sounds, their own body and
---the debug numbers (Main adds them in that order). It goes in the game's world text pass, under the game's own text
---above heads and the progress bar of a timed action, so those show over the player's figure: drawn before the UI
---instead (OnPreUIDraw), the figure covered them, and reading or "I can't see a map." showed nothing (first Windows
---shoot, 2026-12-21).
---The text pass draws the UI elements that follow the game world first, then the progress bar, then the batched text
---(halo notes, speech) [bytecode: IngameState.renderFrameTextInternal]. Vanilla foraging draws its own world layer
---there the same way (setFollowGameWorld, setRenderThisPlayerOnly: client/Foraging/ISSearchManager.lua:1237). One
---element, 0 by 0 so it never takes the mouse, draws the steps there for player 0, then lifts the progress bar above
---the figure's head (the game places it at a fixed height that the figure's head reaches).
---That pass draws each player's view in that player's own coordinates; the steps draw in whole-screen ones, so with
---more than one player on the screen, or in any frame the pass did not draw them (the element hidden with the rest of
---the interface, not created yet, or failing), they are drawn before the UI as they were. The text and the bar are then
---covered again; nothing else changes.
local Log = require("TotalBlindness/Log")
local PlayerAvatar = require("TotalBlindness/PlayerAvatar")

local WorldLayer = {}

local BAR_ANCHOR = 128 -- screen pixels at zoom 1: the game's bar ends this far above the feet [bytecode:
                       -- ActionProgressBar.updateScreenPos]
local BAR_GAP = 6      -- screen pixels between the top of the figure's head and the bar

local steps = {}
local drawnInPass = false -- the text pass drew the steps since the last OnPreUIDraw
local element = nil       -- the element in the game's UI list
local passFailed = false  -- drawing in the pass or making the element failed: drawn before the UI from then on
local barFailed = false

---Adds a step to draw, after the ones added before it.
---@param step function
function WorldLayer.add(step)
    steps[#steps + 1] = step
end

---Pure: how far to move the game's progress bar so it ends gap pixels above the figure's head (negative: up), 0 when
---the head stays under it.
---@param footY number screen y of the feet
---@param top number screen y of the top of the head
---@param zoom number the player's zoom
function WorldLayer.barShift(footY, top, zoom)
    local anchor = footY - BAR_ANCHOR / zoom
    local wanted = top - BAR_GAP
    if wanted < anchor then
        return wanted - anchor
    end
    return 0
end

local function drawSteps()
    for i = 1, #steps do
        steps[i]()
    end
end

-- Only player 0 is on the screen: the pass's coordinates are the whole screen's.
local function alone()
    for playerIndex = 1, 3 do
        if getSpecificPlayer(playerIndex) ~= nil then
            return false
        end
    end
    return getSpecificPlayer(0) ~= nil
end

local function liftBar(playerIndex)
    local bar = UIManager.getProgressBar(playerIndex)
    if bar == nil or not bar:isVisible() then
        return
    end
    local footY, top = PlayerAvatar.overhead(playerIndex)
    if footY == nil then
        return
    end
    local shift = WorldLayer.barShift(footY, top, getCore():getZoom(playerIndex))
    if shift < 0 then
        bar:setY(bar:getY() + shift)
    end
end

---The element's render, in the text pass.
function WorldLayer.renderInPass()
    if passFailed or not alone() then
        return
    end
    local ok, err = pcall(drawSteps)
    if not ok then
        passFailed = true
        Log.error("drawing the blind world under the text above heads failed (" .. tostring(err)
            .. "); it is drawn before the UI from now on, and text above heads is covered again")
        return
    end
    drawnInPass = true
    if not barFailed then
        local barOk, barErr = pcall(liftBar, 0)
        if not barOk then
            barFailed = true
            Log.warn("moving the progress bar above the figure failed (" .. tostring(barErr)
                .. "); it stays where the game puts it")
        end
    end
end

local function makeElement()
    local layer = ISUIElement:new(0, 0, 0, 0)
    layer.prerender = function() end
    layer.render = function() WorldLayer.renderInPass() end
    layer:initialise()
    layer:instantiate()
    layer:setFollowGameWorld(true)
    layer:setRenderThisPlayerOnly(0)
    layer:addToUIManager()
    layer:backMost() -- under other elements that follow the game world: they are drawn over the world
    return layer
end

-- The element in the UI list and shown: the interface hidden (ISUIHandler.setVisibleAllUI hides every element) or the
-- list cleared drops it, and the world is not part of the interface.
local function keepElement()
    if passFailed or ISUIElement == nil or UIManager == nil then
        return
    end
    if element ~= nil and UIManager.getUI():contains(element.javaObject) then
        if not element.javaObject:isVisible() then
            element.javaObject:setVisible(true)
        end
        return
    end
    local ok, made = pcall(makeElement)
    if ok then
        element = made
        Log.info("the blind world is drawn under the text above heads")
    else
        passFailed = true
        Log.warn("making the element for the text pass failed (" .. tostring(made)
            .. "); the blind world is drawn before the UI, and text above heads stays covered")
    end
end

---OnPreUIDraw: draws the steps when the text pass did not.
function WorldLayer.onPreUIDraw()
    if drawnInPass then
        drawnInPass = false
        return
    end
    drawSteps()
    if alone() then
        keepElement()
    end
end

---Tests only: forgets the steps, the element and the failures.
function WorldLayer._reset()
    steps, drawnInPass, element, passFailed, barFailed = {}, false, nil, false, false
end

return WorldLayer
