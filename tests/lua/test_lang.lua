-- The mod's language (Lang.lua): «по дефолту обирається мова гри, якщо там не укр та не англ, то ставимо англ, але в
-- налаштуваннях можна вибрати мову мода» (the owner, 2026-12-21).
local Lang = require("TotalBlindness/Lang")
local Strings = require("TotalBlindness/Strings")

local tests = {}

local function withGame(code, fn)
    local saved = Translator
    Translator = { getLanguage = function() return { name = function() return code end } end }
    Lang.reset()
    local ok, err = pcall(fn)
    Translator = saved
    Lang.reset()
    if not ok then error(err, 0) end
end

function tests.game_language_by_default_english_for_any_other()
    T.eq(Lang.resolve("auto", "UA"), "UA", "a Ukrainian game")
    T.eq(Lang.resolve("auto", "EN"), "EN", "an English game")
    T.eq(Lang.resolve("auto", "DE"), "EN", "a German game: English")
    T.eq(Lang.resolve("EN", "UA"), "EN", "English picked in a Ukrainian game")
    T.eq(Lang.resolve("UA", "DE"), "UA", "Ukrainian picked in a German game")
end

function tests.an_unknown_choice_counts_as_the_games_language()
    Lang.setChoice("DE")
    T.eq(Lang.choice(), "auto")
    Lang.setChoice("UA")
    T.eq(Lang.choice(), "UA")
    Lang.setChoice(nil)
    T.eq(Lang.choice(), "auto")
    T.eq(Lang.CHOICES[1], "auto", "saved by index: the first is the game's language")
    T.eq(Lang.CHOICES[2], "EN")
    T.eq(Lang.CHOICES[3], "UA")
end

function tests.texts_follow_the_choice_in_any_game()
    withGame("UA", function()
        T.eq(Lang.text("IGUI_perks_Echolocation"), "Ехолокація", "the game's language by default")
        Lang.setChoice("EN")
        T.eq(Lang.text("IGUI_perks_Echolocation"), "Echolocation", "English picked")
    end)
    withGame("DE", function()
        T.eq(Lang.text("IGUI_perks_Echolocation"), "Echolocation", "a German game: English")
        Lang.setChoice("UA")
        T.eq(Lang.text("IGUI_perks_Echolocation"), "Ехолокація", "Ukrainian picked")
    end)
end

function tests.the_game_language_is_read_once_and_english_without_the_game()
    local saved, calls = Translator, 0
    Translator = { getLanguage = function()
        calls = calls + 1
        return { name = function() return "UA" end }
    end }
    Lang.reset()
    T.eq(Lang.gameLanguage(), "UA")
    T.eq(Lang.gameLanguage(), "UA")
    T.eq(calls, 1, "cached: it only changes with a restart")
    Translator = nil
    Lang.reset()
    T.eq(Lang.gameLanguage(), "EN", "no Translator: English")
    Translator = saved
    Lang.reset()
end

function tests.placeholders_as_the_games_gettext()
    T.eq(Lang.format("every %1 s", "1.5"), "every 1.5 s")
    T.eq(Lang.format("%2 then %1", "a", "b"), "b then a")
    T.eq(Lang.format("100%% sure"), "100% sure", "%% is a %")
    T.eq(Lang.format("%1 left", nil), "%1 left", "a missing argument stays as it was")
    withGame("UA", function()
        Lang.setChoice("EN")
        T.eq(Lang.text("IGUI_TotalBlindness_AutoLimited", "2.0"), "Automatic clicks: every 2.0 s (server minimum)")
    end)
end

function tests.a_key_the_mod_does_not_have_goes_to_gettext()
    local saved = getText
    getText = function(key, arg) return "game:" .. key .. ":" .. tostring(arg) end
    T.eq(Lang.text("ContextMenu_Read", 1), "game:ContextMenu_Read:1", "vanilla keys stay the game's")
    getText = saved
    withGame("UA", function()
        Strings.EN.Test_OnlyEnglish = "only English"
        T.eq(Lang.text("Test_OnlyEnglish"), "only English", "a key Ukrainian lacks: English")
        Strings.EN.Test_OnlyEnglish = nil
    end)
end

function tests.the_games_own_translations_are_replaced_only_when_they_differ()
    withGame("UA", function()
        T.eq(Lang.differsFromGame(), false, "auto in a Ukrainian game: the game's names are right")
        Lang.setChoice("EN")
        T.truthy(Lang.differsFromGame(), "English in a Ukrainian game")
    end)
    withGame("DE", function()
        T.eq(Lang.differsFromGame(), false, "auto in a German game: the game shows the English files")
        Lang.setChoice("EN")
        T.eq(Lang.differsFromGame(), false, "English picked: the same")
        Lang.setChoice("UA")
        T.truthy(Lang.differsFromGame(), "Ukrainian in a German game")
    end)
end

function tests.both_languages_have_the_same_keys()
    for key in pairs(Strings.EN) do
        T.truthy(Strings.UA[key] ~= nil, "UA has " .. key)
    end
    for key in pairs(Strings.UA) do
        T.truthy(Strings.EN[key] ~= nil, "EN has " .. key)
    end
    T.truthy(Strings.EN.ModDescription ~= nil, "the mod list's description")
    T.truthy(Strings.UA["TotalBlindness.OpticNerveSerum"] ~= nil, "item names")
    T.truthy(Strings.UA.RM_TotalBlindness_Audiobook_Carpentry ~= nil, "audiobook names")
    T.eq(Strings.UA.RM_TotalBlindness_Audiobook_Carpentry_01, nil, "not their lines: those stay the game's")
end

return tests
