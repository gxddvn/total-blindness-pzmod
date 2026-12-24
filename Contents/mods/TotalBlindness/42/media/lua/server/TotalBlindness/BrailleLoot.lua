---Braille books spawn wherever their printed originals do, rarer (spec v2 §43): every vanilla loot list that
---names a skill book also gets its braille edition, at the original's weight times the sandbox option
---BrailleBookRatio (0.5 = one braille book for every two printed ones, the spec's starting point).
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BrailleReading = require("TotalBlindness/BrailleReading")
local LootLists = require("TotalBlindness/LootLists")

local BrailleLoot = {}

---Pure: what to add next to a printed book, for LootLists.
function BrailleLoot.companions(ratio)
    return function(name, weight)
        local braille = BrailleReading.brailleFor(name)
        return braille and { braille, weight * ratio } or nil
    end
end

local function onPreDistributionMerge()
    local ratio = Settings.get("BrailleBookRatio")
    if ratio <= 0 then
        Log.info("braille books do not spawn (BrailleBookRatio 0)")
        return
    end
    local added = LootLists.addEverywhere(BrailleLoot.companions(ratio))
    Log.info("braille books added to " .. tostring(added) .. " loot entries (ratio " .. tostring(ratio) .. ")")
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)

return BrailleLoot
