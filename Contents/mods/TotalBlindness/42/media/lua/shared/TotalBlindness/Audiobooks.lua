---Audiobooks (spec v2 §44–45): one per skill that has both a skill book and a media XP code (LearningData),
---recorded on retail CDs in vanilla's own media system. Any CD player plays them for anyone, blind or not.
---Each teaching line carries the skill's media code (+1), which vanilla ISRadioInteractions turns into XP
---for every player within 5 tiles on the same floor who hears it, once per line, up to the sandbox media XP
---cutoff. So listening together already shares the learning (§46), with vanilla's own limits (§47).
---They are "rare" retail CDs: vanilla has no rare CDs, so about one retail CD in ten is an audiobook.
---New media ids are appended to a save's media list, so adding them never changes discs already in a world
---(RecordedMedia.register/load, docs/game-api.md).
local LearningData = require("TotalBlindness/LearningData")

local Audiobooks = {}

Audiobooks.ID_PREFIX = "TotalBlindness.Audiobook."
Audiobooks.CATEGORY = "CDs"

---The RecMedia entries, as vanilla's recorded_media.lua writes them.
---@return table id -> entry
function Audiobooks.entries()
    local entries = {}
    local color = LearningData.narratorColor
    for _, book in ipairs(LearningData.audiobooks) do
        local key = "RM_TotalBlindness_Audiobook_" .. book.skill
        local lines = {}
        for i, template in ipairs(LearningData.audiobookLines) do
            lines[i] = {
                text = string.format("%s_%02d", key, i),
                r = color[1],
                g = color[2],
                b = color[3],
                codes = (string.gsub(template, "{code}", book.code)),
            }
        end
        entries[Audiobooks.ID_PREFIX .. book.skill] = {
            itemDisplayName = key,
            title = key .. "_Title",
            subtitle = nil,
            author = "RM_TotalBlindness_Audiobook_Author",
            extra = "RM_TotalBlindness_Audiobook_Extra",
            spawning = LearningData.audiobookSpawning,
            category = Audiobooks.CATEGORY,
            lines = lines,
        }
    end
    return entries
end

-- Registered by vanilla ISRecordedMedia.init on Events.OnInitRecordedMedia, with the vanilla entries.
RecMedia = RecMedia or {}
for id, entry in pairs(Audiobooks.entries()) do
    RecMedia[id] = entry
end

return Audiobooks
