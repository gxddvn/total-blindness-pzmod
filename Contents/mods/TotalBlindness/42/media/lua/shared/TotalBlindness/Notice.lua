---A short text over a character about something that happened to them. In multiplayer the results are applied on the
---server, and it does not know the language of a player (Lang), so it sends the text's key and the player's own game
---shows it (client/TotalBlindness/ServerNews.lua).
local Lang = require("TotalBlindness/Lang")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")

local Notice = {}

Notice.COMMAND = "notice"

---@param key string a translation key
---@param good boolean green, else red
function Notice.show(player, key, good)
    if isServer() then
        sendServerCommand(player, EcholocationSkill.COMMAND_MODULE, Notice.COMMAND,
            { id = player:getOnlineID(), key = key, good = good })
    elseif good then
        HaloTextHelper.addGoodText(player, Lang.text(key))
    else
        HaloTextHelper.addBadText(player, Lang.text(key))
    end
end

function Notice.good(player, key)
    Notice.show(player, key, true)
end

function Notice.bad(player, key)
    Notice.show(player, key, false)
end

return Notice
