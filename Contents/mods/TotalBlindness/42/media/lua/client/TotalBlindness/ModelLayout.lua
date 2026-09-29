---Places a character model panel (ISUI3DModel) so its feet stand on a world position on screen, sized
---from the on-screen height of one floor level so it follows the game zoom. Shared by PlayerAvatar and
---FrozenEntities; the sizes are Config.avatar (tunable in -debug, see PlayerAvatar).
local Config = require("TotalBlindness/Config")

local ModelLayout = {}

---@param panel table ISUI3DModel
---@param state table remembers the last size, to resize only when it changes
function ModelLayout.place(panel, state, playerIndex, x, y, z)
    local settings = Config.avatar
    -- Absolute screen coordinates: the panel is top-level (vanilla ISBaseIcon subtracts the viewport
    -- origin only because its parent sits there).
    local footX = isoToScreenX(playerIndex, x, y, z)
    local footY = isoToScreenY(playerIndex, x, y, z)
    local levelHeight = footY - isoToScreenY(playerIndex, x, y, z + 1)
    local height = math.max(8, math.floor(levelHeight * settings.panelLevels))
    local width = math.floor(height * settings.panelAspect)
    if width ~= state.width or height ~= state.height then
        panel:setWidth(width)
        panel:setHeight(height)
        state.width, state.height = width, height
    end
    panel:setX(footX - width / 2)
    panel:setY(footY - height * settings.feetAt)
end

return ModelLayout
