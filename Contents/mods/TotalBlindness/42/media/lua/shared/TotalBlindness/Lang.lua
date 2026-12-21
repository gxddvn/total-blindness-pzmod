---The language of the mod's texts, English or Ukrainian, which a player picks in the mod's options
---(client/TotalBlindness/PlayerOptions.lua). "auto" follows the game: Ukrainian when the game is in Ukrainian,
---English in any other language (the game's own fallback for a language the mod has no files for).
---The game loads its own language's translation files only, so the mod keeps both its languages itself
---(Strings.lua, generated from the translation files by tools/gen_strings.py). Texts the game translates itself
---when it starts (item, trait and skill names) are put in the mod's language by LanguageHooks.lua.
---On a server nobody picks: "auto" there, as getText was before.
local Strings = require("TotalBlindness/Strings")

local Lang = {}

Lang.AUTO = "auto"
---The choices in the mod's options, in the order they are saved (by index: never reorder).
Lang.CHOICES = { Lang.AUTO, "EN", "UA" }

local choice = Lang.AUTO
local gameCode = nil -- cached: the game's language only changes with a restart

---@param value string|nil "auto", "EN" or "UA"; anything else counts as "auto"
function Lang.setChoice(value)
    if value == "EN" or value == "UA" then
        choice = value
    else
        choice = Lang.AUTO
    end
end

---@return string "auto", "EN" or "UA"
function Lang.choice()
    return choice
end

---The game's language code ("EN", "UA", "DE" ...); "EN" if it cannot be read.
---@return string
function Lang.gameLanguage()
    if gameCode == nil then
        local ok, code = pcall(function() return Translator.getLanguage():name() end)
        if not ok or type(code) ~= "string" then
            return "EN" -- not cached: Translator may not be there yet
        end
        gameCode = code
    end
    return gameCode
end

---Forgets the cached game language (tests).
function Lang.reset()
    gameCode = nil
    choice = Lang.AUTO
end

---The language the game itself shows the mod's translation files in: its own if the mod has it, else English.
---@param game string the game's language code
---@return string "EN" or "UA"
function Lang.gameShows(game)
    if Strings[game] ~= nil then
        return game
    end
    return "EN"
end

---@param chosen string "auto", "EN" or "UA"
---@param game string the game's language code
---@return string "EN" or "UA"
function Lang.resolve(chosen, game)
    if chosen == "EN" or chosen == "UA" then
        return chosen
    end
    return Lang.gameShows(game)
end

---@return string "EN" or "UA": the language of the mod's texts now
function Lang.current()
    return Lang.resolve(choice, Lang.gameLanguage())
end

---Whether the mod's language is not the one the game shows the mod's translation files in. Only then do the texts
---the game translates itself (item names, the serum's tooltip, audiobook names) have to be replaced.
---@return boolean
function Lang.differsFromGame()
    local game = Lang.gameLanguage()
    return Lang.resolve(choice, game) ~= Lang.gameShows(game)
end

---The mod's text for a key in the mod's language (English if that language lacks it), or nil.
---@param key string
---@return string|nil
function Lang.raw(key)
    local texts = Strings[Lang.current()]
    local text = texts and texts[key]
    if text == nil then
        text = Strings.EN[key]
    end
    return text
end

---Fills placeholders as the game's getText does: %1..%9 with the arguments, %% with a %. Pass strings: a number
---would read as Lua writes it ("4"), not as the game's Java ("4.0").
---@param text string
---@return string
function Lang.format(text, ...)
    local args = { ... }
    return (string.gsub(text, "%%([%%1-9])", function(mark)
        if mark == "%" then
            return "%"
        end
        local value = args[tonumber(mark)]
        if value == nil then
            return "%" .. mark
        end
        return tostring(value)
    end))
end

---Like getText, in the mod's language. A key the mod does not have (a vanilla one) goes to getText.
---@param key string
---@return string
function Lang.text(key, ...)
    local text = Lang.raw(key)
    if text == nil then
        return getText(key, ...)
    end
    return Lang.format(text, ...)
end

return Lang
