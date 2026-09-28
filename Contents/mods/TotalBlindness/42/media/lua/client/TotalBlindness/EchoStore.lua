---Active echoes per player, one list per kind, so a burst of world sounds cannot push out the geometry
---of a recent click. Oldest entries go first when a list is full. Pure Lua: no game calls.
local EchoStore = {}

---playerIndex -> kind -> array of events, oldest first
local lists = {}

---@param playerIndex integer
---@param event table EchoEvent
---@param capacity integer maximum events of this kind kept for the player
function EchoStore.add(playerIndex, event, capacity)
    local byKind = lists[playerIndex]
    if byKind == nil then
        byKind = {}
        lists[playerIndex] = byKind
    end
    local list = byKind[event.kind]
    if list == nil then
        list = {}
        byKind[event.kind] = list
    end
    list[#list + 1] = event
    while #list > capacity do
        table.remove(list, 1)
    end
end

---Drops events whose time is over.
---@param playerIndex integer
---@param now number ms timestamp
function EchoStore.prune(playerIndex, now)
    local byKind = lists[playerIndex]
    if byKind == nil then
        return
    end
    for _, list in pairs(byKind) do
        local keep = 0
        for i = 1, #list do
            local event = list[i]
            if now < event.expires then
                keep = keep + 1
                list[keep] = event
            end
        end
        for i = #list, keep + 1, -1 do
            list[i] = nil
        end
    end
end

-- Drawing order: clicks before sounds, newest first, so the latest click gets the frame's dash budget.
local KIND_ORDER = { "click", "sound" }

---Calls fn(event) for every active event of the player: clicks, then sounds, newest first in each.
---@param playerIndex integer
---@param fn function
function EchoStore.forEach(playerIndex, fn)
    local byKind = lists[playerIndex]
    if byKind == nil then
        return
    end
    for k = 1, #KIND_ORDER do
        local list = byKind[KIND_ORDER[k]]
        if list ~= nil then
            for i = #list, 1, -1 do
                fn(list[i])
            end
        end
    end
end

---@param playerIndex integer
---@return integer
function EchoStore.count(playerIndex)
    local total = 0
    EchoStore.forEach(playerIndex, function()
        total = total + 1
    end)
    return total
end

---@param playerIndex integer
function EchoStore.clear(playerIndex)
    lists[playerIndex] = nil
end

return EchoStore
