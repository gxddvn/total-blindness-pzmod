local PlayerLook = require("TotalBlindness/PlayerLook")
local LookData = require("TotalBlindness/LookData")
local LookFrames = require("TotalBlindness/LookFrames")

local tests = {}

local DATA = {
    skins = { male = { 0.8, 0.6 }, female = { 0.9, 0.7 } },
    hairTexture = { 1, 1, 1 },
    parts = { "head", "torso", "hips", "thighs_l", "thighs_r", "feet_l", "feet_r" },
    classes = { trousers = { order = 10, hides = "hips thighs_l thighs_r" }, jacket = { order = 30, hides = "torso" },
        backpack = { order = 60, hides = "", bag = true, frontm = "5 6 7", frontf = "6" },
        cap = { order = 80, hides = "", hat = true } },
    order = { hair = 70, beard = 75, weapon = 85, bagBehind = 5 },
    weapons = { ["2handed"] = "bat", ["1handed"] = "pipe", knife = "knife" },
    weaponModels = { handaxe = "handaxe", fireaxe = "axe" },
    hair = {
        male = { crewcut = { "m_short", { Group01 = "crewcut", default = "bald" } }, bald = { false, {} } },
        female = { long = { "f_long", { Group01 = "long", default = "hatlong" } }, hatlong = { "f_hatlong", {} } },
    },
    beards = { full = "beard_full" },
    items = {
        Trousers = { c = "trousers", t = { { 0.2, 0.2, 0.2 }, { 0.6, 0.6, 0.6 } } },
        Jacket = { c = "jacket", t = { { 0.1, 0.1, 0.1 } } },
        Pack = { c = "backpack", t = { { 0.4, 0.4, 0.4 } } },
        Cap = { c = "cap", h = "Group01", t = { { 0.5, 0.5, 0.5 } } },
        Beanie = { c = "cap", t = { { 0.5, 0.5, 0.5 } } },
        Hood = { h = "nohair" },
        Mask = { h = "nohairnobeard" },
        GasMask = { h = "nobeard" },
        Tshirt = { p = "torso", pf = "torso feet", b = { { 1, 1, 1 } } },
        Shoes = { p = "feet", b = { { 0.05, 0.05, 0.05 } } },
    },
    models = { ["skinned/clothes/bob_jacket"] = "jacket" },
}

local function man(items, extra)
    local desc = { female = false, skin = 0, hair = "CrewCut", hairColor = { 0.5, 0.5, 0.5 }, beard = "",
        items = items or {} }
    for k, v in pairs(extra or {}) do
        desc[k] = v
    end
    return desc
end

local function ids(look)
    local out = {}
    for i = 1, #look do
        out[i] = look[i][1]
    end
    return table.concat(out, " ")
end

local function toneOf(look, id)
    for i = 1, #look do
        if look[i][1] == id then
            return look[i][2]
        end
    end
    return nil
end

function tests.dark_things_still_read_on_black()
    T.near(PlayerLook.tone(0), 0.2, 1e-9, "black is a dark grey")
    T.near(PlayerLook.tone(1), 1, 1e-9, "white is white")
    T.truthy(PlayerLook.tone(0.1) > 0.3, "lifted")
    T.near(PlayerLook.tone(2), 1, 1e-9, "clamped")
end

function tests.bare_the_body_is_all_skin_with_its_hair()
    local look = PlayerLook.compose(man(), 2, DATA)
    T.eq(ids(look), "m_body_head m_body_torso m_body_hips m_body_thighs_l m_body_thighs_r m_body_feet_l m_body_feet_r"
        .. " m_short", "every part, then the hair")
    T.near(toneOf(look, "m_body_torso"), PlayerLook.tone(0.8), 1e-9, "the skin's tone")
    T.near(toneOf(PlayerLook.compose(man(nil, { skin = 1 }), 2, DATA), "m_body_head"), PlayerLook.tone(0.6), 1e-9,
        "the second skin")
end

function tests.clothes_hide_what_they_cover_and_draw_in_order()
    local look = PlayerLook.compose(man({ { name = "Jacket", choice = 0 }, { name = "Trousers", choice = 1 },
        { name = "Cap", choice = 0 } }, { beard = "Full" }), 2, DATA)
    T.eq(ids(look), "m_body_head m_body_feet_l m_body_feet_r m_trousers m_jacket m_short beard_full m_cap",
        "the hidden parts left out; trousers, jacket, hair, beard, cap")
    T.near(toneOf(look, "m_trousers"), PlayerLook.tone(0.6), 1e-9, "the trousers' second texture")
end

function tests.textures_on_the_body_tone_its_regions_the_later_on_top()
    local look = PlayerLook.compose(man({ { name = "Tshirt", base = 0 }, { name = "Shoes", base = 0 } }), 2, DATA)
    T.near(toneOf(look, "m_body_torso"), PlayerLook.tone(1), 1e-9, "a white T-shirt")
    T.near(toneOf(look, "m_body_feet_l"), PlayerLook.tone(0.05), 1e-9, "black shoes")
    look = PlayerLook.compose({ female = true, skin = 0, hair = "Long", items = { { name = "Shoes", base = 0 },
        { name = "Tshirt", base = 0 } } }, 2, DATA)
    T.near(toneOf(look, "f_body_feet_r"), PlayerLook.tone(1), 1e-9, "a woman's coverage (pf), worn over the shoes")
    T.eq(toneOf(look, "f_long") ~= nil, true, "her hair")
end

function tests.a_tint_darkens_its_item()
    local look = PlayerLook.compose(man({ { name = "Trousers", choice = 1, tint = { 0.5, 0.5, 0.5 } } }), 2, DATA)
    T.near(toneOf(look, "m_trousers"), PlayerLook.tone(0.3), 1e-9, "tinted")
end

function tests.bags_go_behind_except_where_they_hang_in_front()
    local items = { { name = "Jacket", choice = 0 }, { name = "Pack", choice = 0 } }
    T.eq(ids(PlayerLook.compose(man(items), 2, DATA)), "m_body_head m_body_hips m_body_thighs_l m_body_thighs_r"
        .. " m_body_feet_l m_body_feet_r m_backpack m_jacket m_short", "facing the camera: behind the body")
    local back = ids(PlayerLook.compose(man(items), 6, DATA))
    T.truthy(string.find(back, "m_jacket m_backpack m_short", 1, true) ~= nil, "back to it: over the jacket")
    T.truthy(string.find(ids(PlayerLook.compose(man(items), 5, DATA)), "m_jacket m_backpack", 1, true) ~= nil,
        "a man's front list")
    local woman = ids(PlayerLook.compose({ female = true, skin = 0, hair = "Long", items = items }, 5, DATA))
    T.truthy(string.find(woman, "f_backpack f_jacket", 1, true) ~= nil, "a woman's own list")
end

function tests.hats_decide_the_hair_under_them()
    T.truthy(string.find(ids(PlayerLook.compose(man({ { name = "Cap" } }), 2, DATA)), "m_short", 1, true),
        "a cap of Group01 keeps a crew cut")
    T.eq(string.find(ids(PlayerLook.compose(man({ { name = "Beanie" } }), 2, DATA)), "m_short", 1, true), nil,
        "a hat without a category: the default alternate, bald under it")
    local hood = ids(PlayerLook.compose(man({ { name = "Hood" } }, { beard = "Full" }), 2, DATA))
    T.eq(string.find(hood, "m_short", 1, true), nil, "a hood up hides the hair")
    T.truthy(string.find(hood, "beard_full", 1, true), "not the beard")
    local mask = ids(PlayerLook.compose(man({ { name = "Cap" }, { name = "Mask" } }, { beard = "Full" }), 2, DATA))
    T.eq(string.find(mask, "beard", 1, true), nil, "a full mask hides both, whatever else is worn")
    T.eq(string.find(mask, "m_short", 1, true), nil, "")
    local woman = ids(PlayerLook.compose({ female = true, skin = 0, hair = "Long", items = { { name = "Beanie" } } },
        2, DATA))
    T.truthy(string.find(woman, "f_hatlong", 1, true), "long hair under a hat: the game's hat version of it")
end

function tests.what_the_hand_holds_is_drawn_over_the_rest()
    local look = ids(PlayerLook.compose(man({ { name = "Cap" } }, { weapon = "2handed" }), 2, DATA))
    T.truthy(string.find(look, "m_cap m_weapon_bat", 1, true), "a bat in hand, after the cap")
    T.eq(string.find(ids(PlayerLook.compose(man(nil, { weapon = "" }), 2, DATA)), "weapon", 1, true), nil,
        "empty hands: nothing")
    T.eq(string.find(ids(PlayerLook.compose(man(nil, { weapon = "trumpet" }), 2, DATA)), "weapon", 1, true), nil,
        "something the table does not know: nothing")
    T.truthy(string.find(ids(PlayerLook.compose({ female = true, skin = 0, hair = "Long", weapon = "knife",
        items = {} }, 2, DATA)), "f_weapon_knife", 1, true), "a woman's knife")
end

function tests.a_weapon_draws_as_its_own_models_shape()
    T.eq(PlayerLook.weaponClass("HandAxe", "1handed", DATA), "handaxe",
        "a hand axe is an axe, not the one-handed pipe (the owner, 2026-11-02: «сокира показується як нож»)")
    T.eq(PlayerLook.weaponClass("FireAxe", "2handed", DATA), "axe", "a model's name in any case")
    T.eq(PlayerLook.weaponClass("ModdedSword", "1handed", DATA), "pipe", "another mod's model: by the variable")
    T.eq(PlayerLook.weaponClass(nil, "knife", DATA), "knife", "no model read: by the variable")
    T.eq(PlayerLook.weaponClass("HandAxe", "", DATA), nil, "the variable says nothing is held: nothing")
    T.eq(PlayerLook.weaponClass("Flashlight", nil, DATA), nil, "no variable: nothing")
    local look = ids(PlayerLook.compose(man(nil, { weapon = "1handed", weaponModel = "HandAxe" }), 2, DATA))
    T.truthy(string.find(look, "m_weapon_handaxe", 1, true), "the look holds the hand axe")
end

function tests.a_mask_hides_the_beard_only_and_leaves_the_hair_to_the_hat()
    local look = ids(PlayerLook.compose(man({ { name = "GasMask" } }, { beard = "Full" }), 2, DATA))
    T.eq(string.find(look, "beard", 1, true), nil, "no beard through the mask")
    T.truthy(string.find(look, "m_short", 1, true), "the hair stays")
    local woman = ids(PlayerLook.compose({ female = true, skin = 0, hair = "Long", items = { { name = "GasMask" },
        { name = "Beanie" } } }, 2, DATA))
    T.truthy(string.find(woman, "f_hatlong", 1, true), "a hat after the mask still puts the hair under it")
end

function tests.style_names_compare_without_case()
    T.truthy(string.find(ids(PlayerLook.compose(man(nil, { hair = "CREWCUT", beard = "full" }), 2, DATA)),
        "m_short beard_full", 1, true), "as the game compares them")
end

function tests.clothes_the_table_does_not_know_go_by_their_model()
    local look = PlayerLook.compose(man({ { name = "SomeModJacket", model = "media\\models_X\\Skinned\\Clothes\\Bob_Jacket.X" },
        { name = "SomeModRing", model = "static\\clothes\\m_ring" } }), 2, DATA)
    T.truthy(string.find(ids(look), "m_jacket", 1, true), "a mod's jacket on the game's mesh")
    T.near(toneOf(look, "m_jacket"), PlayerLook.tone(0.45), 1e-9, "in a middle grey")
    T.eq(PlayerLook.modelKey("Skinned\\Clothes\\Bob_Jacket.X"), "skinned/clothes/bob_jacket", "keys as LookData's")
end

function tests.the_game_data_covers_a_whole_outfit()
    local look = PlayerLook.compose({ female = false, skin = 2, hair = "CrewCut", hairColor = { 0.3, 0.25, 0.2 },
        beard = "Full", beardColor = { 0.25, 0.2, 0.15 },
        items = { { name = "Trousers_Denim", choice = 0 }, { name = "HoodieDOWN_WhiteTINT", choice = 0 },
            { name = "Bag_ALICEpack", choice = 0 }, { name = "Hat_BaseballCap", choice = 2 },
            { name = "Shoes_Black", base = 0 } } }, 6, LookData)
    local all = ids(look)
    for _, id in ipairs({ "m_body_head", "m_body_feet_l", "m_trousers", "m_hoodie", "m_bigpack", "m_cap", "m_short",
        "beard_full" }) do
        T.truthy(string.find(all, id, 1, true), id .. " is worn")
    end
    T.eq(string.find(all, "m_body_torso", 1, true), nil, "the hoodie hides the torso")
    for i = 1, #look do
        T.truthy(LookFrames.layers[look[i][1]] ~= nil, look[i][1] .. " has frames")
    end
end

-- A player the way the game shows them to Lua.
local function colour(r, g, b)
    return { getRedFloat = function() return r end, getGreenFloat = function() return g end,
        getBlueFloat = function() return b end }
end

local function fakePlayer(state)
    local function worn()
        local list = {}
        for i, it in ipairs(state.items) do
            local clothing = { hasModel = function() return it.model ~= nil end, getModel = function() return it.model end }
            local item = { getClothingItem = function() return clothing end,
                getClothingItemName = function() return it.name end,
                getVisual = function()
                    if it.broken then error("no visual") end
                    return { getTextureChoice = function() return it.choice or 0 end,
                        getBaseTexture = function() return 0 end, getTint = function() return colour(1, 1, 1) end }
                end }
            list[i] = { getItem = function() return item end }
        end
        return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
    end
    return {
        isFemale = function() return false end,
        getHumanVisual = function()
            if state.blind then error("no visual") end
            return { getSkinTextureIndex = function() return 0 end, getHairModel = function() return state.hair end,
                getHairColor = function() return colour(0.5, 0.5, 0.5) end, getBeardModel = function() return "" end,
                getBeardColor = function() return colour(0.5, 0.5, 0.5) end }
        end,
        getWornItems = worn,
    }
end

function tests.the_look_is_read_again_when_the_clothes_change()
    PlayerLook._reset()
    local state = { hair = "CrewCut", items = { { name = "Trousers_Denim" } } }
    local player = fakePlayer(state)
    local first = PlayerLook.forPlayer(0, player, 2, 0)
    T.truthy(string.find(ids(first), "m_trousers", 1, true), "trousers")
    T.eq(PlayerLook.forPlayer(0, player, 2, 100), first, "the same look until something changes")
    state.items[2] = { name = "Jacket_Black" }
    T.eq(PlayerLook.forPlayer(0, player, 2, 200), first, "not read again within the refresh")
    PlayerLook.onClothingUpdated(player)
    local second = PlayerLook.forPlayer(0, player, 2, 300)
    T.truthy(string.find(ids(second), "m_jacket", 1, true), "read again after the game said the clothes changed")
    state.hair = "Bald"
    T.truthy(string.find(ids(PlayerLook.forPlayer(0, player, 2, 2400)), "m_short", 1, true) == nil,
        "and every couple of seconds (a haircut)")
    PlayerLook._reset()
end

function tests.a_failure_gives_the_default_figure_for_a_while_then_it_is_tried_again()
    PlayerLook._reset()
    local state = { blind = true, hair = "CrewCut", items = {} }
    local player = fakePlayer(state)
    T.eq(PlayerLook.forPlayer(0, player, 2, 0), nil, "the default figure")
    state.blind = false
    T.eq(PlayerLook.forPlayer(0, player, 2, 1000), nil, "not tried again at once")
    T.truthy(PlayerLook.forPlayer(0, player, 2, 6000) ~= nil, "tried again a few seconds later")
    T.truthy(PlayerLook.forPlayer(1, fakePlayer({ hair = "CrewCut", items = {} }), 2, 0) ~= nil,
        "another player is not held back by it")
    local real = PlayerLook.compose
    PlayerLook.compose = function() error("broken data") end
    PlayerLook._reset()
    T.eq(PlayerLook.forPlayer(0, player, 2, 0), nil, "putting it together failed: the default figure")
    PlayerLook.compose = real
    T.truthy(PlayerLook.forPlayer(0, player, 2, 6000) ~= nil, "and again later")
    PlayerLook._reset()
end

function tests.a_broken_item_is_left_out_and_a_broken_player_gets_the_default_figure()
    PlayerLook._reset()
    local look = PlayerLook.forPlayer(0, fakePlayer({ hair = "CrewCut", items = { { name = "Trousers_Denim" },
        { name = "Jacket_Black", broken = true } } }), 2, 0)
    T.truthy(string.find(ids(look), "m_trousers", 1, true), "the rest of the outfit")
    T.eq(string.find(ids(look), "m_jacket", 1, true), nil, "without the item that failed")
    PlayerLook._reset()
    T.eq(PlayerLook.forPlayer(0, fakePlayer({ blind = true, hair = "", items = {} }), 2, 0), nil,
        "no look: the default figure")
    PlayerLook._reset()
end

return tests
