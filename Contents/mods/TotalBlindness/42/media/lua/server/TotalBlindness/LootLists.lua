---Adds the mod's items to vanilla's loot lists next to the items they belong with: a braille book by its printed
---original (BrailleLoot), the eye surgeon's things by a scalpel (SurgeryLoot).
---Loot lists are flat arrays of name, weight pairs (server/Items/ProceduralDistributions.lua); all tables under
---ProceduralDistributions, Distributions, SuburbsDistributions and VehicleDistributions are walked.
local LootLists = {}

---Appends to one flat loot list. companions(name, weight) returns a flat list of name, weight pairs to add, or nil.
---@return integer entries added
function LootLists.addToList(list, companions)
    local additions = {}
    for i = 1, #list - 1, 2 do
        local name, weight = list[i], list[i + 1]
        if type(name) == "string" and type(weight) == "number" and weight > 0 then
            local extra = companions(name, weight)
            for j = 1, extra and #extra or 0 do
                additions[#additions + 1] = extra[j]
            end
        end
    end
    for i = 1, #additions do
        list[#list + 1] = additions[i]
    end
    return #additions / 2
end

---Walks every table below root once; each `items` array is a loot list.
function LootLists.addToTables(root, companions, seen)
    if type(root) ~= "table" or seen[root] then
        return 0
    end
    seen[root] = true
    local added = 0
    if type(root.items) == "table" then
        added = added + LootLists.addToList(root.items, companions)
    end
    for key, value in pairs(root) do
        if key ~= "items" and type(value) == "table" then
            added = added + LootLists.addToTables(value, companions, seen)
        end
    end
    return added
end

---Every loot table of the game. To be called on OnPreDistributionMerge.
function LootLists.addEverywhere(companions)
    local seen, added = {}, 0
    for _, root in ipairs({ ProceduralDistributions, Distributions, SuburbsDistributions, VehicleDistributions }) do
        added = added + LootLists.addToTables(root, companions, seen)
    end
    return added
end

return LootLists
