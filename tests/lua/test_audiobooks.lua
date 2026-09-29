local Audiobooks = require("TotalBlindness/Audiobooks")

local tests = {}

function tests.one_audiobook_per_skill_with_teaching_lines()
    local entries = Audiobooks.entries()
    local count = 0
    for _ in pairs(entries) do count = count + 1 end
    T.eq(count, 23, "23 skills have a book series and a media code")
    local carpentry = entries["TotalBlindness.Audiobook.Carpentry"]
    T.eq(carpentry.category, "CDs", "a retail CD")
    T.eq(carpentry.spawning, 2, "rare")
    T.eq(#carpentry.lines, 10, "ten lines")
    T.eq(carpentry.lines[2].text, "RM_TotalBlindness_Audiobook_Carpentry_02", "line keys match the generated translations")
    T.eq(carpentry.lines[2].codes, "CRP+1", "teaching line: Carpentry media XP")
    T.eq(carpentry.lines[1].codes, "BOR-1", "the first line only eases boredom")
    T.eq(entries["TotalBlindness.Audiobook.FirstAid"].lines[5].codes, "DOC+1", "First Aid is DOC")
end

function tests.audiobooks_are_added_to_vanillas_media_table()
    T.truthy(RecMedia ~= nil and RecMedia["TotalBlindness.Audiobook.Cooking"] ~= nil, "in RecMedia at load")
end

return tests
