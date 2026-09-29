---Braille books spawn wherever their printed originals do, rarer (spec v2 §43): every vanilla loot list that
---names a skill book also gets its braille edition, at the original's weight times the sandbox option
---BrailleBookRatio (0.5 = one braille book for every two printed ones, the spec's starting point).
---Loot lists are flat arrays of name, weight pairs (server/Items/ProceduralDistributions.lua); all tables
---under ProceduralDistributions, Distributions, SuburbsDistributions and VehicleDistributions are walked.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BrailleReading = require("TotalBlindness/BrailleReading")

local BrailleLoot = {}

---Appends braille editions to one flat loot list.
---@return integer entries added
function BrailleLoot.addToList(list, ratio)
    local additions = {}
    for i = 1, #list - 1, 2 do
        local name, weight = list[i], list[i + 1]
        if type(name) == "string" and type(weight) == "number" and weight > 0 then
            local braille = BrailleReading.brailleFor(name)
            if braille ~= nil then
                additions[#additions + 1] = braille
                additions[#additions + 1] = weight * ratio
            end
        end
    end
    for i = 1, #additions do
        list[#list + 1] = additions[i]
    end
    return #additions / 2
end

---Walks every table below root once; each `items` array is a loot list.
function BrailleLoot.addToTables(root, ratio, seen)
    if type(root) ~= "table" or seen[root] then
        return 0
    end
    seen[root] = true
    local added = 0
    if type(root.items) == "table" then
        added = added + BrailleLoot.addToList(root.items, ratio)
    end
    for key, value in pairs(root) do
        if key ~= "items" and type(value) == "table" then
            added = added + BrailleLoot.addToTables(value, ratio, seen)
        end
    end
    return added
end

local function onPreDistributionMerge()
    local ratio = Settings.get("BrailleBookRatio")
    if ratio <= 0 then
        Log.info("braille books do not spawn (BrailleBookRatio 0)")
        return
    end
    local seen, added = {}, 0
    for _, root in ipairs({ ProceduralDistributions, Distributions, SuburbsDistributions, VehicleDistributions }) do
        added = added + BrailleLoot.addToTables(root, ratio, seen)
    end
    Log.info("braille books added to " .. tostring(added) .. " loot entries (ratio " .. tostring(ratio) .. ")")
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)

return BrailleLoot
