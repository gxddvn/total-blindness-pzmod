---Per-player preferences in the game's mod options (spec v2 §16, §18–19): the mod's language, the echolocation key,
---automatic mode and its interval. Server-wide balance is in Settings (sandbox options).
---The language comes first, named in both languages so a player finds it whatever the game shows (the owner,
---2026-12-21). The mod's own texts, the trait's and the skill's names and the mod list follow it at once; book and
---disc names the next time a world loads (LanguageHooks.lua).
require "PZAPI/ModOptions"
local Config = require("TotalBlindness/Config")
local Lang = require("TotalBlindness/Lang")
local LanguageHooks = require("TotalBlindness/LanguageHooks")
local Log = require("TotalBlindness/Log")

local PlayerOptions = {}

-- Non-ASCII letters are UTF-8 byte escapes, as in Strings.lua: written as they are, the game shows them broken
-- (docs/game-api.md, "Non-ASCII text in Lua").
---"Language / Мова"
PlayerOptions.LANGUAGE_NAME = "Language / \208\156\208\190\208\178\208\176"
---In the order of Lang.CHOICES: the game saves the index. "Game language / Як у грі", "English", "Українська".
PlayerOptions.LANGUAGE_VALUES = {
    "Game language / \208\175\208\186 \209\131 \208\179\209\128\209\150",
    "English",
    "\208\163\208\186\209\128\208\176\209\151\208\189\209\129\209\140\208\186\208\176",
}

-- relabel() names everything in the mod's language. The options screen reads the names when it is built, right
-- after the saved values are loaded (MainOptions:addModOptionsPanel), through getText, which gives back a text
-- that is not a key as it is.
local options = PZAPI.ModOptions:create(Config.MOD_ID, Config.MOD_ID)
local languageOption = options:addComboBox("language", PlayerOptions.LANGUAGE_NAME)
-- as addItem would fill it, without its getText
languageOption.values = { PlayerOptions.LANGUAGE_VALUES[1], PlayerOptions.LANGUAGE_VALUES[2],
    PlayerOptions.LANGUAGE_VALUES[3] }
languageOption.selected = 1
options:addDescription("UI_TotalBlindness_LanguageNote")
local languageNote = options.data[#options.data] -- addDescription returns nothing
-- Up to 0.9.0 the key was saved as "echoClick" with K by default, which is the game's "Display FPS" too (takeOldKey).
local OLD_KEY_ID, OLD_KEY_DEFAULT = "echoClick", Keyboard.KEY_K
local keyOption = options:addKeyBind("echoKey", "", Keyboard.KEY_Z, "")
local autoOption = options:addTickBox("echoAuto", "", false, "")
local intervalOption = options:addSlider("echoAutoInterval", "", 0.5, 15, 0.5, 4, "")

---The language picked in the options: "auto", "EN" or "UA". A combobox's value is its index (vanilla
---ModOptions.lua: getValue returns `selected`).
---@return string
function PlayerOptions.language()
    return Lang.CHOICES[languageOption:getValue()] or Lang.AUTO
end

---Names the options in the mod's language.
function PlayerOptions.relabel()
    options.name = Lang.text("UI_TotalBlindness_Options")
    languageNote.text = Lang.text("UI_TotalBlindness_LanguageNote")
    keyOption.name = Lang.text("UI_TotalBlindness_EchoKey")
    keyOption.tooltip = Lang.text("UI_TotalBlindness_EchoKeyTooltip")
    autoOption.name = Lang.text("UI_TotalBlindness_AutoEcho")
    autoOption.tooltip = Lang.text("UI_TotalBlindness_AutoEchoTooltip")
    intervalOption.name = Lang.text("UI_TotalBlindness_AutoEchoInterval")
    intervalOption.tooltip = Lang.text("UI_TotalBlindness_AutoEchoIntervalTooltip")
end

---Takes a language: the mod's texts and the options' names; with `names`, item and audiobook names too, which is
---done only before a world loads, so one world never mixes two.
---@param choice string "auto", "EN" or "UA"
---@param names boolean|nil
function PlayerOptions.takeLanguage(choice, names)
    Lang.setChoice(choice)
    PlayerOptions.relabel()
    if names then
        local ok, err = pcall(LanguageHooks.apply)
        if not ok then
            Log.error("language: applying it failed: " .. tostring(err))
        end
    end
end

-- Apply in the options screen: the new index, before the option stores it.
languageOption.onChangeApply = function(_, selected)
    PlayerOptions.takeLanguage(Lang.CHOICES[selected] or Lang.AUTO)
end

---Takes the key a player of 0.9.0 or older chose. K, the default then, is dropped for the new default: the game saves
---every option at once, so K in the file mostly means "never changed". The old line is one the game does not know any
---more; taken out of what it keeps (OtherOptions), it is gone with the next save. So the file never holds both, and a K
---chosen from now on, saved under the new name, stays.
local function takeOldKey()
    local kept = PZAPI.ModOptions.OtherOptions or {}
    for i = #kept, 1, -1 do
        local fields = luautils.split(kept[i], "|") -- type|mod|option|value, as the game reads it
        if fields[1] == "keybind" and fields[2] == Config.MOD_ID and fields[3] == OLD_KEY_ID then
            local key = tonumber(fields[4])
            if key ~= nil then -- else a line the game glued to the next one while the mod was off: left as it is
                if key ~= OLD_KEY_DEFAULT then
                    keyOption.key = key
                end
                table.remove(kept, i)
            end
        end
    end
end

-- The game loads the saved values whenever it builds its options screen; the language is taken right after.
-- A Lua reload runs this file again: it wraps the game's function, not its own previous wrapper.
local loaded = false
local vanillaLoad = PZAPI.ModOptions.TotalBlindness_vanillaLoad or PZAPI.ModOptions.load
PZAPI.ModOptions.TotalBlindness_vanillaLoad = vanillaLoad
function PZAPI.ModOptions.load(self, ...)
    local result = vanillaLoad(self, ...)
    takeOldKey()
    loaded = true
    PlayerOptions.takeLanguage(PlayerOptions.language())
    return result
end

---Reads the saved values before any screen does, so item and audiobook names are set before a world loads. The
---game reads the same file again for its screen: nothing changes there.
local function takeSavedLanguage()
    if not loaded then
        local ok, err = pcall(PZAPI.ModOptions.load, PZAPI.ModOptions)
        if not ok then
            Log.warn("language: reading the saved mod options failed: " .. tostring(err))
        end
    end
    PlayerOptions.takeLanguage(PlayerOptions.language(), true)
end

-- OnInitWorld: in IsoWorld.init, before the audiobook list is read and the map's items load [bytecode].
Events.OnGameBoot.Add(takeSavedLanguage)
Events.OnInitWorld.Add(takeSavedLanguage)
PlayerOptions.relabel()

---@return integer
function PlayerOptions.echoKey()
    return keyOption:getValue()
end

---@return boolean
function PlayerOptions.autoEcho()
    return autoOption:getValue() == true
end

---@return number seconds
function PlayerOptions.autoIntervalSeconds()
    return intervalOption:getValue()
end

return PlayerOptions
