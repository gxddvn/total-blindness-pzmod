---The player's own look as layers (design D11): what the game shows of them (body and skin, hair and its colour, the
---beard, every worn item with its texture and tint) read from the game, and put together as LookSprites draws it.
---Clothes that are meshes draw as their class's layer (LookData.classes: a jacket, trousers, a cap, a backpack...)
---and hide the body parts the game hides under them; clothes that are textures give their tone to the body regions
---they cover; under a hat the hair is the style the game puts under that hat (or none), and a mask hides the beard.
---What the right hand holds draws as the shape of its own model's class (design D17).
---Every layer gets a tone from its albedo, lifted so that dark clothes still read on black. The look is read again
---when the game says the clothes changed (OnClothingUpdated) and every couple of seconds (a haircut, a dye, a beard
---growing); when reading it fails, that player's figure is the default one for a few seconds, then it is tried again.
local Log = require("TotalBlindness/Log")
local LookData = require("TotalBlindness/LookData")

local PlayerLook = {}

local REFRESH_MS = 2000
local AFTER_EQUIP_MS = 500 -- read again this soon after an item is equipped: the game may set its Weapon variable later
local RETRY_MS = 5000 -- after reading or putting together a player's look failed
local GREY = { 0.45, 0.45, 0.45 } -- an item whose colours are not known
local WEAPON_ALBEDO = 0.45 -- a weapon in hand: wood and steel in one grey

local looks = {}    -- playerIndex -> { player, desc, readAt, stale, failedAt, composed = { [facing] = look | false } }
local warned = {}   -- what failed -> true once logged
local optional = {} -- name of an optional read -> true once it failed (it is then skipped)

local function warnOnce(what, err)
    if not warned[what] then
        warned[what] = true
        Log.warn(what .. ": " .. tostring(err))
    end
end

---Pure: the tone a layer of this albedo (0..1) is drawn in. As tools/gen_looks.py's tone_of.
function PlayerLook.tone(albedo)
    albedo = math.max(0, math.min(1, albedo))
    return 0.2 + 0.8 * albedo ^ 0.55
end

local function luminance(c, tint)
    local r, g, b = c[1], c[2], c[3]
    if tint ~= nil then
        r, g, b = r * tint[1], g * tint[2], b * tint[3]
    end
    return 0.299 * r + 0.587 * g + 0.114 * b
end

---Pure: a model path as the game gives it, as LookData.models keys it.
function PlayerLook.modelKey(path)
    local key = string.lower(string.gsub(tostring(path), "\\", "/"))
    key = string.gsub(key, "^media/models_x/", "")
    key = string.gsub(key, "^x:", "")
    key = string.gsub(key, "%.x$", "")
    return key
end

local function words(text, into)
    for word in string.gmatch(text or "", "%S+") do
        into[word] = true
    end
    return into
end

-- How much of the hair a hat category hides: none, the hair, the hair and the beard. "nobeard" (a mask) is apart: it
-- hides the beard only and leaves the hair to the hat.
local HIDES_HAIR = { nohair = 1, nohairnobeard = 2 }

---Pure: the class of what the right hand holds (design D17): its model's (LookData.weaponModels, by the model's name
---in lower case), else the one the game's animation variable Weapon names (D14: another mod's weapon); nil when the
---variable says nothing is held (the hand is empty, or what it holds is no weapon).
function PlayerLook.weaponClass(model, weapon, data)
    if weapon == nil or weapon == "" then
        return nil
    end
    local class = model ~= nil and data.weaponModels ~= nil and data.weaponModels[string.lower(tostring(model))] or nil
    return class or (data.weapons ~= nil and data.weapons[weapon]) or nil
end

---Pure: the look of a character described by `desc` (PlayerLook.describe) facing `direction` (1..8): a bag hangs
---behind the body except in the facings where it is in front of it (LookData.classes' front lists).
---@return table look { { layer id, tone }, ... } back to front
function PlayerLook.compose(desc, direction, data)
    data = data or LookData
    local female = desc.female and true or false
    local sex = female and "f_" or "m_"
    local skins = female and data.skins.female or data.skins.male
    local skin = skins[(desc.skin or 0) + 1] or skins[1]
    local region = {}
    local hidden = {}
    local worn = {}
    local hatCategory = nil
    local noBeard = false
    for i = 1, #(desc.items or {}) do
        local item = desc.items[i]
        local info = data.items[item.name or ""]
        local class = info and info.c
        if class == nil and info == nil and item.model ~= nil then
            class = data.models[PlayerLook.modelKey(item.model)]
        end
        local spec = class and data.classes[class]
        if spec ~= nil then
            local colours = info and info.t
            local colour = colours and (colours[(item.choice or 0) + 1] or colours[1]) or GREY
            words(spec.hides, hidden)
            local order = spec.order
            if spec.bag and not words(female and spec.frontf or spec.frontm, {})[tostring(direction)] then
                order = data.order.bagBehind
            end
            if spec.hat and (info == nil or info.h == nil) and hatCategory == nil then
                hatCategory = "default"
            end
            worn[#worn + 1] = { order, i, sex .. class, luminance(colour, item.tint) }
        end
        -- A hood, a balaclava or a hat decides the hair under it, whether or not it draws: the most it hides wins.
        if info ~= nil and info.h == "nobeard" then
            noBeard = true
        elseif info ~= nil and info.h ~= nil and (hatCategory == nil or hatCategory == "default"
                or (HIDES_HAIR[info.h] or 0) > (HIDES_HAIR[hatCategory] or 0)) then
            hatCategory = info.h
        end
        if spec == nil and info ~= nil and info.p ~= nil then
            local colours = info.b
            local colour = colours and (colours[(item.base or 0) + 1] or colours[1]) or GREY
            local albedo = luminance(colour, item.tint)
            for name in string.gmatch((female and info.pf) or info.p, "%S+") do
                region[name] = albedo -- a later item lies over an earlier one
            end
        end
    end
    local noHair = HIDES_HAIR[hatCategory] ~= nil
    local styles = female and data.hair.female or data.hair.male
    local style = string.lower(desc.hair or "") -- the game compares style names without case
    if hatCategory ~= nil and not noHair and styles[style] ~= nil then
        style = styles[style][2][hatCategory] or style
    end
    local hairStyle = styles[style]
    if not noHair and hairStyle ~= nil and hairStyle[1] then
        worn[#worn + 1] = { data.order.hair, 0, hairStyle[1], luminance(data.hairTexture, desc.hairColor) }
    end
    -- What the right hand holds: its own model's shape (design D17), else by the game's variable Weapon (D14).
    local weapon = PlayerLook.weaponClass(desc.weaponModel, desc.weapon, data)
    if weapon then
        worn[#worn + 1] = { data.order.weapon, 0, sex .. "weapon_" .. weapon, WEAPON_ALBEDO }
    end
    local beard = data.beards[string.lower(desc.beard or "")]
    if not female and beard ~= nil and hatCategory ~= "nohairnobeard" and not noBeard then
        worn[#worn + 1] = { data.order.beard, 0, beard, luminance(data.hairTexture, desc.beardColor or desc.hairColor) }
    end
    table.sort(worn, function(a, b)
        if a[1] ~= b[1] then
            return a[1] < b[1]
        end
        return a[2] < b[2]
    end)
    local look = {}
    for i = 1, #data.parts do
        local part = data.parts[i]
        if not hidden[part] then
            local albedo = region[string.match(part, "^[^_]+")] or skin
            look[#look + 1] = { sex .. "body_" .. part, PlayerLook.tone(albedo) }
        end
    end
    for i = 1, #worn do
        look[#look + 1] = { worn[i][3], PlayerLook.tone(worn[i][4]) }
    end
    return look
end

local function colourOf(c)
    if c == nil then
        return nil
    end
    return { c:getRedFloat(), c:getGreenFloat(), c:getBlueFloat() }
end

-- Reads one thing the game may not give (no vanilla Lua calls it, or a mod's item lacks it): nil when it fails.
local function maybe(name, read, a, b)
    if optional[name] then
        return nil
    end
    local ok, value = pcall(read, a, b)
    if ok then
        return value
    end
    optional[name] = true
    Log.warn("reading the player's look (" .. name .. ") failed and is skipped: " .. tostring(value))
    return nil
end

local function beardColour(visual)
    return colourOf(visual:getBeardColor())
end

local function model(clothing, female)
    return clothing:hasModel() and clothing:getModel(female) or nil
end

-- The animation variable the game picks its swings by (AnimSets/player/melee, ranged): "" when nothing is held.
local function weaponOf(player)
    return player:getVariableString("Weapon")
end

-- The model the game draws in the right hand (HandWeapon.getStaticModel: a variant's own [bytecode]), or nil.
local function heldModel(player)
    local item = player:getPrimaryHandItem()
    return item ~= nil and item:getStaticModel() or nil
end

-- The i-th worn item as the look needs it, or nil for what is not clothing.
local function readItem(worn, i, female)
    local item = worn:get(i):getItem()
    local clothing = item and item:getClothingItem()
    if clothing == nil then
        return nil
    end
    local itemVisual = item:getVisual()
    return { name = item:getClothingItemName(), choice = itemVisual:getTextureChoice(),
        base = itemVisual:getBaseTexture(), tint = colourOf(itemVisual:getTint(clothing)),
        model = maybe("item model", model, clothing, female) }
end

---What the game shows of a character: { female, skin, hair, hairColor, beard, beardColor, weapon, weaponModel,
---items = { { name, choice, base, tint, model } } }, the items in the order they are worn.
function PlayerLook.describe(player)
    local visual = player:getHumanVisual()
    local female = player:isFemale()
    local desc = { female = female, skin = visual:getSkinTextureIndex(), hair = visual:getHairModel(),
        hairColor = colourOf(visual:getHairColor()), beard = visual:getBeardModel(),
        beardColor = maybe("beard colour", beardColour, visual), weapon = maybe("weapon", weaponOf, player),
        weaponModel = maybe("weapon model", heldModel, player), items = {} }
    local worn = player:getWornItems()
    for i = 0, worn:size() - 1 do
        local ok, entry = pcall(readItem, worn, i, female)
        if not ok then
            warnOnce("reading a worn item's look failed; such items are left out", entry)
        elseif entry ~= nil then
            desc.items[#desc.items + 1] = entry
        end
    end
    return desc
end

local function signature(desc)
    local parts = { tostring(desc.female), tostring(desc.skin), tostring(desc.hair), tostring(desc.beard),
        tostring(desc.weapon), tostring(desc.weaponModel) }
    for _, c in ipairs({ desc.hairColor or {}, desc.beardColor or {} }) do
        parts[#parts + 1] = string.format("%.2f,%.2f,%.2f", c[1] or 0, c[2] or 0, c[3] or 0)
    end
    for i = 1, #desc.items do
        local it = desc.items[i]
        local t = it.tint or {}
        parts[#parts + 1] = string.format("%s/%s/%s/%.2f,%.2f,%.2f", tostring(it.name), tostring(it.choice),
            tostring(it.base), t[1] or 1, t[2] or 1, t[3] or 1)
    end
    return table.concat(parts, ";")
end

---The look to draw for a player facing `direction` (1..8) now: { { layer id, tone }, ... } back to front, or nil when
---it cannot be had (the figure is then the default one; it is tried again a few seconds later).
function PlayerLook.forPlayer(playerIndex, player, direction, now)
    local entry = looks[playerIndex]
    if entry == nil or entry.player ~= player then
        entry = { player = player, readAt = -REFRESH_MS, stale = true, composed = {} }
        looks[playerIndex] = entry
    end
    if entry.failedAt ~= nil then
        if now - entry.failedAt < RETRY_MS then
            return nil
        end
        entry.failedAt, entry.stale = nil, true
    end
    if entry.recheckAt ~= nil and now >= entry.recheckAt then
        entry.recheckAt, entry.stale = nil, true
    end
    if entry.stale or now - entry.readAt >= REFRESH_MS then
        entry.readAt, entry.stale = now, false
        local ok, desc = pcall(PlayerLook.describe, player)
        if not ok then
            entry.failedAt = now
            warnOnce("reading the player's look failed; their figure is the default one for now", desc)
            return nil
        end
        local sig = signature(desc)
        if sig ~= entry.signature then
            entry.signature, entry.desc, entry.composed = sig, desc, {}
        end
    end
    if entry.desc == nil then
        return nil
    end
    local look = entry.composed[direction]
    if look == nil then
        local ok, composed = pcall(PlayerLook.compose, entry.desc, direction)
        if not ok then
            entry.failedAt = now
            warnOnce("putting the player's look together failed; their figure is the default one for now", composed)
            return nil
        end
        look = composed
        entry.composed[direction] = look
    end
    return look
end

---OnClothingUpdated: the look is read again on the next frame.
---@param player IsoGameCharacter
function PlayerLook.onClothingUpdated(player)
    for _, entry in pairs(looks) do
        if entry.player == player then
            entry.stale = true
        end
    end
end

---OnEquipPrimary: the look is read again on the next frame, and once more a moment later.
---@param player IsoGameCharacter
function PlayerLook.onEquip(player)
    for _, entry in pairs(looks) do
        if entry.player == player then
            entry.stale, entry.recheckAt = true, getTimestampMs() + AFTER_EQUIP_MS
        end
    end
end

---@param playerIndex integer
function PlayerLook.reset(playerIndex)
    looks[playerIndex] = nil
end

---Tests only.
function PlayerLook._reset()
    looks, warned, optional = {}, {}, {}
end

return PlayerLook
