---The eyes in vanilla's health panel (design D19): under Head, a line for each eye that went blind, was lost or got
---infected during the game; Head is listed for them even when nothing else is wrong with it. Total Blindness picked at character
---creation adds no lines.
---Wraps two methods of ISHealthPanel.lua: getDamagedParts (which parts are listed) and doDrawItem (a part's lines; it
---returns where the next part starts, and the list takes each row's height from that).
local Log = require("TotalBlindness/Log")
local Eyes = require("TotalBlindness/Eyes")
local EyeInfection = require("TotalBlindness/EyeInfection")
local Lang = require("TotalBlindness/Lang")

local HealthPanelEyes = {}

HealthPanelEyes.TEXTS = {
    left = { blind = "IGUI_TotalBlindness_LeftEyeBlind", lost = "IGUI_TotalBlindness_LeftEyeLost",
        infected = "IGUI_TotalBlindness_LeftEyeInfected" },
    right = { blind = "IGUI_TotalBlindness_RightEyeBlind", lost = "IGUI_TotalBlindness_RightEyeLost",
        infected = "IGUI_TotalBlindness_RightEyeInfected" },
}
HealthPanelEyes.COURSES = {
    worse = "IGUI_TotalBlindness_InfectionWorse",
    held = "IGUI_TotalBlindness_InfectionHeld",
    healing = "IGUI_TotalBlindness_InfectionHealing",
}

local INDENT = 15 -- vanilla's, for a part's lines
local GAP = 5     -- vanilla's, under a part's last line
local RED, GREEN, BLUE = 0.89, 0.28, 0.28 -- vanilla's, for an injury

---The lines for a character's eyes, left first.
---@return table texts
function HealthPanelEyes.lines(player)
    local lines = {}
    for i = 1, #Eyes.SIDES do
        local side = Eyes.SIDES[i]
        local injury = Eyes.injury(player, side)
        if injury ~= nil then
            lines[#lines + 1] = "- " .. Lang.text(HealthPanelEyes.TEXTS[side][injury])
        elseif Eyes.infected(player, side) then
            local course = EyeInfection.courseOf(player)
            lines[#lines + 1] = "- " .. Lang.text(HealthPanelEyes.TEXTS[side].infected)
                .. (course ~= nil and ", " .. Lang.text(HealthPanelEyes.COURSES[course]) or "")
        end
    end
    return lines
end

---Pure: the listed parts with the head among them, in vanilla's order (by the part's index).
---@param parts table the list, changed in place
---@param indexOf function part -> its index
function HealthPanelEyes.withHead(parts, head, indexOf)
    local headIndex = indexOf(head)
    for i = 1, #parts do
        local index = indexOf(parts[i])
        if index == headIndex then
            return parts
        elseif index > headIndex then
            table.insert(parts, i, head)
            return parts
        end
    end
    parts[#parts + 1] = head
    return parts
end

local function partIndex(part)
    return BodyPartType.ToIndex(part:getType())
end

-- As vanilla's getDamagedParts: a remote patient's body is a copy the server sends to the doctor.
local function headOf(patient)
    local body = patient:getBodyDamage()
    if isClient() and not patient:isLocalPlayer() then
        body = patient:getBodyDamageRemote()
    end
    return body:getBodyPart(BodyPartType.Head)
end

local failed = false

-- Vanilla's panel must keep working whatever happens here: a failure is logged once and switches the lines off.
local function guarded(fallback, fn)
    if failed then
        return fallback
    end
    local ok, result = pcall(fn)
    if ok then
        return result
    end
    failed = true
    Log.error("the eyes in the health panel failed and are switched off: " .. tostring(result))
    return fallback
end

local installed = false

function HealthPanelEyes.install()
    if installed then
        return
    end
    installed = true
    if ISHealthPanel == nil or ISHealthPanel.getDamagedParts == nil or ISHealthBodyPartListBox == nil
        or ISHealthBodyPartListBox.doDrawItem == nil then
        Log.warn("ISHealthPanel is not as expected; the health panel does not show the eyes")
        return
    end
    local getDamagedParts = ISHealthPanel.getDamagedParts
    ISHealthPanel.getDamagedParts = function(self, ...)
        local parts = getDamagedParts(self, ...)
        return guarded(parts, function()
            local patient = self:getPatient()
            if #HealthPanelEyes.lines(patient) == 0 then
                return parts
            end
            return HealthPanelEyes.withHead(parts, headOf(patient), partIndex)
        end)
    end
    local doDrawItem = ISHealthBodyPartListBox.doDrawItem
    ISHealthBodyPartListBox.doDrawItem = function(self, y, item, alt, ...)
        local bottom = doDrawItem(self, y, item, alt, ...)
        return guarded(bottom, function()
            if item.item.bodyPart:getType() ~= BodyPartType.Head then
                return bottom
            end
            local lines = HealthPanelEyes.lines(self.parent:getPatient())
            local height = getTextManager():getFontHeight(UIFont.Small)
            for i = 1, #lines do
                self:drawText(lines[i], INDENT, bottom - GAP + (i - 1) * height, RED, GREEN, BLUE, 1, UIFont.Small)
            end
            return bottom + #lines * height
        end)
    end
end

return HealthPanelEyes
