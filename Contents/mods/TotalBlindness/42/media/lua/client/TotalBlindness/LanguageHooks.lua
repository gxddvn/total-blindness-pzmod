---Puts the mod's language (Lang.lua) on the texts the game translates itself, in its own language. Checked against
---the game's code (B42.23.0) [bytecode]:
--- * Item names: an item takes its name from its script's DisplayName when it is made or loaded
---   (InventoryItem.load, setRecordedMediaIndex), and Item:setDisplayName changes it. The serum's tooltip likewise
---   (Item:setTooltip).
--- * Audiobook names: a disc takes its name from its media's itemDisplayName, through getText, when it is made or
---   loaded. The media list is read from RecMedia when a world loads (ZomboidRadio.Init), so the mod's name is put
---   in there before. Their titles and lines stay in the game's language (the owner, 2026-12-21).
---   Both are set when a world is about to load (OnInitWorld comes before ZomboidRadio.Init in IsoWorld.init, and
---   the map's items load after it), never in the middle of one: a world's items all carry one language.
--- * The trait's name and description, the skill's name and the mod's description in the mod list are read once
---   and kept by the game (no setter), but every screen showing them is Lua: the methods those screens call are
---   replaced for the mod's own objects, as B42 mods do (__classmetatables[X.class].__index).
---Not reached: texts the game's Java shows by itself (an XP gain's skill name) and the sandbox options, which
---stay in the game's language.
local Lang = require("TotalBlindness/Lang")
local Strings = require("TotalBlindness/Strings")
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Registries = require("TotalBlindness/Registries")

local LanguageHooks = {}

LanguageHooks.TRAIT_NAME = "UI_trait_totalblindness"
LanguageHooks.PERK_ID = "Echolocation"
LanguageHooks.PERK_NAME = "IGUI_perks_Echolocation"
LanguageHooks.MOD_DESCRIPTION = "ModDescription"
LanguageHooks.ITEM_PREFIX = Config.MOD_ID .. "."
LanguageHooks.TOOLTIPS = {
    ["TotalBlindness.OpticNerveSerum"] = "Tooltip_TotalBlindness_OpticNerveSerum",
    ["TotalBlindness.EyeDrops"] = "Tooltip_TotalBlindness_EyeDrops",
    ["TotalBlindness.EyeSpoon"] = "Tooltip_TotalBlindness_EyeSpoon",
    ["TotalBlindness.EyeContainer"] = "Tooltip_TotalBlindness_EyeContainer",
    ["TotalBlindness.ZombieEye"] = "Tooltip_TotalBlindness_ZombieEye",
    ["TotalBlindness.ZombieEyeInContainer"] = "Tooltip_TotalBlindness_ZombieEyeInContainer",
}
LanguageHooks.AUDIOBOOK_PREFIX = "TotalBlindness.Audiobook."
LanguageHooks.AUDIOBOOK_NAME = "RM_TotalBlindness_Audiobook_"

-- Item scripts ----------------------------------------------------------------------------------------------------

local function itemScript(fullType)
    local ok, script = pcall(function() return ScriptManager.instance:getItem(fullType) end)
    if ok then
        return script
    end
    return nil
end

---The game's own name of an item: its translation in the game's language (a plain lookup, whatever the script
---says now, so a script renamed before a Lua reload does not count).
local function gameName(fullType)
    local ok, name = pcall(getItemNameFromFullType, fullType)
    if ok and type(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

---Names the mod's items (and the serum's tooltip) in the mod's language, or gives them back the game's when the
---mod's language is the game's. Items made or loaded from now on take the name.
---@return integer how many scripts were changed
function LanguageHooks.applyItems()
    local replace = Lang.differsFromGame()
    local changed = 0
    for fullType in pairs(Strings.EN) do
        if string.sub(fullType, 1, #LanguageHooks.ITEM_PREFIX) == LanguageHooks.ITEM_PREFIX then
            local script = itemScript(fullType)
            if script ~= nil then
                local name
                if replace then
                    name = Lang.raw(fullType)
                else
                    name = gameName(fullType)
                end
                if name ~= nil and script:getDisplayName() ~= name then
                    script:setDisplayName(name)
                    changed = changed + 1
                end
            end
        end
    end
    for fullType, key in pairs(LanguageHooks.TOOLTIPS) do
        local script = itemScript(fullType)
        if script ~= nil then
            -- a key goes through getText when the tooltip is shown; the mod's text, not being a key, shows as it is
            local tooltip = replace and Lang.raw(key) or key
            if tooltip ~= nil and script:getTooltip() ~= tooltip then
                script:setTooltip(tooltip)
            end
        end
    end
    return changed
end

---Puts the audiobooks' names in the mod's language into RecMedia (Audiobooks.lua), which the game reads when a world
---loads. A name that is not a translation key shows as it is (getText gives back what it cannot find).
---@param recMedia table|nil RecMedia
---@return integer how many entries were changed
function LanguageHooks.applyAudiobooks(recMedia)
    if type(recMedia) ~= "table" then
        return 0
    end
    local replace = Lang.differsFromGame()
    local changed = 0
    for id, entry in pairs(recMedia) do
        local prefix = LanguageHooks.AUDIOBOOK_PREFIX
        if type(id) == "string" and string.sub(id, 1, #prefix) == prefix then
            local key = LanguageHooks.AUDIOBOOK_NAME .. string.sub(id, #prefix + 1)
            local name = replace and Lang.raw(key) or key
            if name ~= nil and entry.itemDisplayName ~= name then
                entry.itemDisplayName = name
                changed = changed + 1
            end
        end
    end
    return changed
end

-- Methods the game's screens call ---------------------------------------------------------------------------------

---The method table of a Java class exposed to Lua, found by the class's name (inner classes too).
---@param className string e.g. "zombie.characters.skills.PerkFactory$Perk"
---@return table|nil
function LanguageHooks.classIndex(className)
    local metatables = __classmetatables
    if metatables == nil then
        return nil
    end
    local wanted = "class " .. className
    for class, metatable in pairs(metatables) do
        if tostring(class) == wanted and type(metatable) == "table" and type(metatable.__index) == "table" then
            return metatable.__index
        end
    end
    return nil
end

---Replaces a method of a Java class for the objects `replace` returns a text for; others keep the game's.
---Installing twice (a Lua reload) wraps the game's method, not the previous replacement.
---@return boolean whether it is in place
function LanguageHooks.replaceMethod(className, method, replace)
    local index = LanguageHooks.classIndex(className)
    local keep = "TotalBlindness_original_" .. method
    local original = index and (rawget(index, keep) or index[method])
    if original == nil then
        Log.warn("language: " .. className .. ":" .. method .. " not found; it stays in the game's language")
        return false
    end
    rawset(index, keep, original)
    -- every object of the class comes through here, in vanilla's screens: any failure gives the game's own text
    index[method] = function(self, ...)
        local ok, text = pcall(replace, self)
        if ok and text ~= nil then
            return text
        end
        return original(self, ...)
    end
    return true
end

---@return string|nil the key of our trait's name; its description's is that and "Desc"
local function ourTraitKey(definition)
    local trait = definition:getType()
    if trait == nil then
        return nil
    end
    if trait == Registries.getTotalBlindnessTrait() then
        return LanguageHooks.TRAIT_NAME
    end
    for _, eye in pairs(Registries.EYE_TRAIT_IDS) do
        for _, id in pairs(eye) do
            if trait == Registries.getTrait(id) then
                return "UI_trait_" .. string.gsub(id, ":", "_")
            end
        end
    end
    return nil
end

local function isOurPerk(perk)
    return perk ~= nil and perk:getId() == LanguageHooks.PERK_ID
end

---Replaces the methods; call once when the mod loads.
function LanguageHooks.install()
    LanguageHooks.replaceMethod("zombie.characters.traits.CharacterTraitDefinition", "getLabel", function(definition)
        local key = ourTraitKey(definition)
        return key and Lang.raw(key)
    end)
    LanguageHooks.replaceMethod("zombie.characters.traits.CharacterTraitDefinition", "getDescription",
        function(definition)
            local key = ourTraitKey(definition)
            return key and Lang.raw(key .. "Desc")
        end)
    LanguageHooks.replaceMethod("zombie.characters.skills.PerkFactory$Perk", "getName", function(perk)
        return isOurPerk(perk) and Lang.raw(LanguageHooks.PERK_NAME) or nil
    end)
    LanguageHooks.replaceMethod("zombie.gameStates.ChooseGameInfo$Mod", "getDescription", function(mod)
        return mod:getId() == Config.MOD_ID and Lang.raw(LanguageHooks.MOD_DESCRIPTION) or nil
    end)
    -- vanilla's skill screens also ask PerkFactory.getPerkName(perk) (a static method: a field of its table)
    if PerkFactory ~= nil and PerkFactory.getPerkName ~= nil then
        local original = rawget(PerkFactory, "TotalBlindness_original_getPerkName") or PerkFactory.getPerkName
        rawset(PerkFactory, "TotalBlindness_original_getPerkName", original)
        PerkFactory.getPerkName = function(perk, ...)
            local ok, ours = pcall(isOurPerk, perk)
            if ok and ours then
                return Lang.raw(LanguageHooks.PERK_NAME)
            end
            return original(perk, ...)
        end
    end
end

---Puts the mod's language on the items and audiobooks (the methods read it each time). Call when the game starts
---and when a world is about to load, not while one is loaded.
function LanguageHooks.apply()
    local items = LanguageHooks.applyItems()
    local audiobooks = LanguageHooks.applyAudiobooks(RecMedia)
    Log.debug("language " .. Lang.current() .. " (picked " .. Lang.choice() .. ", game " .. Lang.gameLanguage()
        .. "): " .. items .. " item name(s), " .. audiobooks .. " audiobook name(s) changed")
end

local ok, err = pcall(LanguageHooks.install)
if not ok then
    Log.error("language: installing the hooks failed: " .. tostring(err))
end

return LanguageHooks
