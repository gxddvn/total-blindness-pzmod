-- The game's own translations in the mod's language (LanguageHooks.lua) and the language option (PlayerOptions.lua).
-- «Назви книг треба перекласти … Текст аудіокниги не треба перекладати» (the owner, 2026-12-21).
local Lang = require("TotalBlindness/Lang")
local Strings = require("TotalBlindness/Strings")
local Registries = require("TotalBlindness/Registries")

local tests = {}

local function inGame(code, choice, fn)
    local saved = Translator
    Translator = { getLanguage = function() return { name = function() return code end } end }
    Lang.reset()
    Lang.setChoice(choice)
    local ok, err = pcall(fn)
    Translator = saved
    Lang.reset()
    if not ok then error(err, 0) end
end

local function fakeClass(name)
    return setmetatable({}, { __tostring = function() return "class " .. name end })
end

local function script(name, tooltip)
    return { name = name, tip = tooltip,
        getDisplayName = function(self) return self.name end, setDisplayName = function(self, v) self.name = v end,
        getTooltip = function(self) return self.tip end, setTooltip = function(self, v) self.tip = v end }
end

function tests.item_names_and_the_serum_tooltip_follow_the_mod_language()
    local LanguageHooks = require("TotalBlindness/LanguageHooks")
    local serumKey = "TotalBlindness.OpticNerveSerum"
    local book = "TotalBlindness.BrailleBookCarpentry1"
    local scripts = {
        [serumKey] = script("Сироватка (гра)", "Tooltip_TotalBlindness_OpticNerveSerum"),
        [book] = script("Теслярство I (гра)", nil),
    }
    local gameNames = { [serumKey] = "Сироватка (гра)", [book] = "Теслярство I (гра)" }
    local saved, savedLookup = ScriptManager, getItemNameFromFullType
    ScriptManager = { instance = { getItem = function(_, fullType) return scripts[fullType] end } }
    getItemNameFromFullType = function(fullType) return gameNames[fullType] end
    inGame("UA", "auto", function()
        T.eq(LanguageHooks.applyItems(), 0, "the game's language: its own names stay")
        Lang.setChoice("EN")
        T.eq(LanguageHooks.applyItems(), 2, "English picked: both items renamed")
        T.eq(scripts[serumKey].name, Strings.EN[serumKey])
        T.eq(scripts[book].name, Strings.EN[book])
        T.eq(scripts[serumKey].tip, Strings.EN.Tooltip_TotalBlindness_OpticNerveSerum, "the tooltip as text")
        Lang.setChoice("auto")
        LanguageHooks.applyItems()
        T.eq(scripts[serumKey].name, "Сироватка (гра)", "back to auto: the game's own name again")
        T.eq(scripts[serumKey].tip, "Tooltip_TotalBlindness_OpticNerveSerum", "and the tooltip's key")
        -- a Lua reload while the scripts still carry English: the game's name comes from its translation anyway
        Lang.setChoice("EN")
        LanguageHooks.applyItems()
        Lang.setChoice("auto")
        LanguageHooks.applyItems()
        T.eq(scripts[book].name, "Теслярство I (гра)", "the game's own name, not what the script said")
    end)
    ScriptManager, getItemNameFromFullType = saved, savedLookup
end

function tests.audiobook_names_not_their_lines_follow_the_mod_language()
    local LanguageHooks = require("TotalBlindness/LanguageHooks")
    local media = {
        ["TotalBlindness.Audiobook.Carpentry"] = { itemDisplayName = "RM_TotalBlindness_Audiobook_Carpentry",
            title = "RM_TotalBlindness_Audiobook_Carpentry_Title" },
        ["Base.SomeAlbum"] = { itemDisplayName = "RM_SomeAlbum" },
    }
    inGame("UA", "EN", function()
        T.eq(LanguageHooks.applyAudiobooks(media), 1, "only the mod's audiobooks")
        local carpentry = media["TotalBlindness.Audiobook.Carpentry"]
        T.eq(carpentry.itemDisplayName, Strings.EN.RM_TotalBlindness_Audiobook_Carpentry)
        T.eq(media["TotalBlindness.Audiobook.Carpentry"].title, "RM_TotalBlindness_Audiobook_Carpentry_Title",
            "the title stays the game's")
        T.eq(media["Base.SomeAlbum"].itemDisplayName, "RM_SomeAlbum", "vanilla media untouched")
        Lang.setChoice("auto")
        LanguageHooks.applyAudiobooks(media)
        T.eq(media["TotalBlindness.Audiobook.Carpentry"].itemDisplayName, "RM_TotalBlindness_Audiobook_Carpentry",
            "the game's language: the key again")
    end)
    T.eq(LanguageHooks.applyAudiobooks(nil), 0, "no RecMedia: nothing")
end

function tests.trait_skill_and_mod_list_texts_replaced_for_the_mods_own_objects()
    local LanguageHooks = require("TotalBlindness/LanguageHooks")
    local traitClass, perkClass, modClass = fakeClass("zombie.characters.traits.CharacterTraitDefinition"),
        fakeClass("zombie.characters.skills.PerkFactory$Perk"), fakeClass("zombie.gameStates.ChooseGameInfo$Mod")
    local traitIndex = { getLabel = function() return "game label" end,
        getDescription = function() return "game description" end, getType = function(self) return self.type end }
    local perkIndex = { getName = function() return "game skill" end, getId = function(self) return self.id end }
    local modIndex = { getDescription = function() return "game mod" end, getId = function(self) return self.id end }
    local savedMetas, savedTrait, savedFactory = __classmetatables, Registries.getTotalBlindnessTrait, PerkFactory
    __classmetatables = { [traitClass] = { __index = traitIndex }, [perkClass] = { __index = perkIndex },
        [modClass] = { __index = modIndex } }
    Registries.getTotalBlindnessTrait = function() return "blind" end
    PerkFactory = { getPerkName = function() return "game skill (static)" end }
    LanguageHooks.install()
    LanguageHooks.install() -- a Lua reload: wraps the game's methods again, not its own
    local function object(index, fields) return setmetatable(fields, { __index = index }) end
    local ours, theirs = object(traitIndex, { type = "blind" }), object(traitIndex, { type = "deaf" })
    local eye = object(traitIndex, { type = "totalblindness:lefteyelost" })
    local echo, cooking = object(perkIndex, { id = "Echolocation" }), object(perkIndex, { id = "Cooking" })
    local mod, other = object(modIndex, { id = "TotalBlindness" }), object(modIndex, { id = "SomeMod" })
    inGame("UA", "EN", function()
        T.eq(ours:getLabel(), "Total Blindness")
        T.eq(ours:getDescription(), Strings.EN.UI_trait_totalblindnessDesc)
        T.eq(theirs:getLabel(), "game label", "other traits keep the game's")
        T.eq(eye:getLabel(), Strings.EN.UI_trait_totalblindness_lefteyelost, "an eye's trait too")
        T.eq(eye:getDescription(), Strings.EN.UI_trait_totalblindness_lefteyelostDesc)
        T.eq(echo:getName(), "Echolocation")
        T.eq(PerkFactory.getPerkName(echo), "Echolocation", "the static lookup too")
        T.eq(cooking:getName(), "game skill")
        T.eq(PerkFactory.getPerkName(cooking), "game skill (static)")
        T.eq(mod:getDescription(), Strings.EN.ModDescription)
        T.eq(other:getDescription(), "game mod")
        Lang.setChoice("UA")
        T.eq(ours:getLabel(), "Повна сліпота", "read each time: no restart needed")
        T.eq(echo:getName(), "Ехолокація")
    end)
    local broken = object(traitIndex, { type = "blind" })
    Registries.getTotalBlindnessTrait = function() error("the registry is not ready") end
    T.eq(broken:getLabel(), "game label", "a failure in the mod's check gives the game's own text")
    Registries.getTotalBlindnessTrait = function() return "blind" end
    T.eq(PerkFactory.getPerkName("not a perk"), "game skill (static)", "a caller passing something else")
    T.truthy(type(rawget(traitIndex, "TotalBlindness_original_getLabel")) == "function", "the game's method kept")
    T.eq(rawget(traitIndex, "TotalBlindness_original_getLabel")(ours), "game label", "kept as the game's, not ours")
    __classmetatables, Registries.getTotalBlindnessTrait, PerkFactory = savedMetas, savedTrait, savedFactory
end

function tests.a_class_the_game_does_not_expose_leaves_the_text_alone()
    local LanguageHooks = require("TotalBlindness/LanguageHooks")
    local saved = __classmetatables
    __classmetatables = {}
    T.eq(LanguageHooks.replaceMethod("zombie.Nowhere", "getName", function() return "x" end), false)
    __classmetatables = nil
    T.eq(LanguageHooks.classIndex("zombie.Nowhere"), nil, "no class metatables at all")
    __classmetatables = saved
end

function tests.the_language_option_comes_first_and_is_taken_from_the_saved_options()
    local boot, created
    local savedPZAPI, savedKeyboard, savedBoot = PZAPI, Keyboard, Events.OnGameBoot
    Keyboard = { KEY_K = 37, KEY_Z = 44 }
    Events.OnGameBoot = { Add = function(fn) boot = fn end, Remove = function() end }
    local function add(options, option)
        options.data[#options.data + 1] = option
        option.getValue = option.getValue or function(self) return self.value end
        return option
    end
    PZAPI = { ModOptions = {
        create = function(_, id, name)
            created = { id = id, name = name, data = {} }
            function created:addComboBox(oid, oname)
                return add(self, { type = "combobox", id = oid, name = oname, values = {}, selected = 1,
                    getValue = function(o) return o.selected end })
            end
            function created:addDescription(text) self.data[#self.data + 1] = { type = "description", text = text } end
            function created:addKeyBind(oid, oname, key) return add(self, { type = "keybind", id = oid, key = key,
                getValue = function(o) return o.key end }) end
            function created:addTickBox(oid, oname, value)
                return add(self, { type = "tickbox", id = oid, value = value })
            end
            function created:addSlider(oid, oname, min, max, step, value)
                return add(self, { type = "slider", id = oid, value = value })
            end
            return created
        end,
        load = function() created.data[1].selected = 2 end, -- the saved file says English
    } }
    package.preload["PZAPI/ModOptions"] = function() end
    package.loaded["TotalBlindness/PlayerOptions"] = nil
    local ok, err = pcall(function()
        local PlayerOptions = require("TotalBlindness/PlayerOptions")
        T.eq(created.data[1].name, "Language / Мова", "first, named in both languages")
        T.eq(#created.data[1].values, 3)
        T.eq(created.data[2].type, "description", "the note under it")
        inGame("UA", "auto", function()
            boot() -- OnGameBoot: reads the saved options before any screen
            T.eq(Lang.choice(), "EN", "the saved choice taken")
            T.eq(created.name, Strings.EN.UI_TotalBlindness_Options, "the options named in it")
            T.eq(created.data[3].name, Strings.EN.UI_TotalBlindness_EchoKey)
            local LanguageHooks = require("TotalBlindness/LanguageHooks")
            local realApply, applied = LanguageHooks.apply, 0
            LanguageHooks.apply = function() applied = applied + 1 end
            created.data[1].onChangeApply(created.data[1], 3)
            created.data[1].selected = 3 -- vanilla stores it right after (MainOptions, gameOption.apply)
            T.eq(Lang.choice(), "UA", "picked in the options screen")
            T.eq(applied, 0, "book names wait for the next world: one world never mixes two languages")
            boot()
            T.eq(applied, 1, "a world about to load (OnInitWorld, as OnGameBoot) takes them")
            LanguageHooks.apply = realApply
            T.eq(created.data[3].name, Strings.UA.UI_TotalBlindness_EchoKey)
            T.eq(created.data[2].text, Strings.UA.UI_TotalBlindness_LanguageNote)
            T.eq(PlayerOptions.echoKey(), 44, "the other options still work")
        end)
    end)
    package.loaded["TotalBlindness/PlayerOptions"], package.preload["PZAPI/ModOptions"] = nil, nil
    PZAPI, Keyboard, Events.OnGameBoot = savedPZAPI, savedKeyboard, savedBoot
    Lang.reset()
    if not ok then error(err, 0) end
end

return tests
