---Total Blindness test kit (docs/testing.md, "Test save"): a helper for the in-game tests, switched on only in a test
---save's mods.txt and never shipped (tools/package.py packs Contents/mods only).
---The first time a save loads, it lays named bags on each player's square: a weapon of each of the look's 31 classes
---(design D17), a garment of each of its 22 classes (D11), what the mod adds to read, hear and inject, and tools for
---the own-sound echoes (D9). The loot window lists each bag by its name. Right-clicking the world opens
---"Total Blindness test": Echolocation's level, zombies at the clicked square (standing, knocked down, crawling), a car
---there with its key and a full tank, god mode, a serum and the serums injected in the world (design D18), and
---the sandbox options the test plan switches. Those change at once:
---the debug menu's sandbox editor sets only the Java option (SandboxOptions.set [bytecode]), and the mod reads
---SandboxVars, which follow it only after a reload.
local TestKit = {}

local TAG = "[TotalBlindnessTestKit] "
local KEY = "TotalBlindnessTestKit" -- player modData: { bags = true once laid, god = god mode wanted }

local BAG_TYPE = "Base.Bag_DuffelBag"

TestKit.BAGS = {
    {
        name = "Test: weapons, one of each class (5d, 5h)",
        items = {
            -- TF 5h's own list first, then one of every other class (gen_looks.py WEAPON_RULES)
            "Base.HandAxe", "Base.Axe", "Base.Machete", "Base.Crowbar", "Base.Pan", "Base.Shovel", "Base.Shotgun",
            "Base.BaseballBat", "Base.Hammer", "Base.KitchenKnife", "Base.SpearCrafted", "Base.MetalPipe",
            "Base.Pistol", "Base.Revolver", "Base.HuntingRifle", "Base.AssaultRifle", "Base.Sledgehammer",
            "Base.PickAxe", "Base.Katana", "Base.MeatCleaver", "Base.ChairLeg", "Base.GuitarAcoustic",
            "Base.CanoePadel", "Base.GardenFork", "Base.Plank", "Base.TennisRacket", "Base.Rake", "Base.Screwdriver",
            "Base.Golfclub", "Base.Molotov", "Base.ClosedUmbrellaBlack",
            "Base.9mmClip", "Base.Bullets9mmBox", "Base.ShotgunShellsBox",
        },
    },
    {
        name = "Test: clothes, one of each class (5b)",
        items = {
            "Base.Trousers_Denim", "Base.Shorts_LongDenim", "Base.Boilersuit", "Base.Jumper_RoundNeck",
            "Base.HoodieDOWN_WhiteTINT", "Base.HoodieUP_WhiteTINT", "Base.Jacket_Black", "Base.Jacket_Padded",
            "Base.JacketLong_Random", "Base.Vest_HighViz", "Base.Apron_White", "Base.PonchoYellowDOWN",
            "Base.Bag_Schoolbag", "Base.Bag_BigHikingBag", "Base.Bag_DuffelBag", "Base.Bag_Satchel",
            "Base.Hat_BaseballCap", "Base.Hat_BaseballCap_Reverse", "Base.Hat_Cowboy", "Base.Hat_Army",
            "Base.Hat_CrashHelmetFULL", "Base.Hat_WoolyHat",
        },
    },
    {
        name = "Test: braille, audiobooks, serum, map (17-23, 27)",
        items = {
            "TotalBlindness.BrailleBookCarpentry1", "TotalBlindness.BrailleBookCarpentry2", "Base.BookCarpentry1",
            "Base.Magazine_Popular", "Base.CDplayer", "Base.Battery", "Base.Battery", "Base.Disc_Retail",
            "Base.Disc_Retail", "TotalBlindness.OpticNerveSerum", "TotalBlindness.OpticNerveSerum",
            "TotalBlindness.OpticNerveSerum", "Base.MuldraughMap",
            "Base.Scalpel", "Base.Tweezers", "Base.SutureNeedle", "Base.AlcoholWipes",
        },
        -- retail CDs recorded with these audiobooks (Audiobooks.ID_PREFIX .. skill), as vanilla's "DBG: Change
        -- recording" does (InvContextMedia.changeRecording)
        audiobooks = { "Carpentry", "Cooking" },
    },
    {
        name = "Test: hammer, nails, planks, saw (7a)",
        items = {
            "Base.Hammer", "Base.Saw", "Base.Sledgehammer",
            "Base.Plank", "Base.Plank", "Base.Plank", "Base.Plank", "Base.Plank", "Base.Plank",
            "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails",
            "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails",
        },
    },
}

---The sandbox options the test plan switches: the first value is the default (Settings.DEFAULTS).
TestKit.OPTIONS = {
    { name = "EchoClickCooldown", label = "Click: pause between clicks (6)", values = { 0.8, 2 } },
    { name = "EchoAutoMinInterval", label = "Automatic: shortest interval (10)", values = { 0.5, 3 } },
    { name = "EchoEngineRadius", label = "Running car: tiles around it (5f)", values = { 4, 1 } },
    { name = "SerumSuccessChance", label = "Serum: chance of success (21)", values = { 0.25, 1, 0 } },
    { name = "SerumLastAlwaysWorks", label = "Serum: the world's last always works (21)", values = { true, false } },
    { name = "SerumCount", label = "Serums per world (21)", values = { 2, 3, 1 } },
    { name = "SurgerySuccessChance", label = "Surgery: chance of success (27)", values = { 0.25, 1 } },
}

TestKit.LEVELS = { 0, 1, 2, 3, 5, 8, 10 }

local function say(player, text)
    print(TAG .. text)
    if player ~= nil and HaloTextHelper ~= nil then
        HaloTextHelper.addText(player, text)
    end
end

local function state(player)
    local data = player:getModData()
    data[KEY] = data[KEY] or {}
    return data[KEY]
end

-- Loaded and ready, as vanilla's own spawned guns (SpawnItems.lua).
local function loadGun(gun)
    if gun:getMagazineType() ~= nil then
        gun:setContainsClip(true)
    end
    gun:setRoundChambered(true)
    gun:setCurrentAmmoCount(gun:getMaxAmmo())
end

local function fillBag(container, spec)
    local missing = {}
    for _, fullType in ipairs(spec.items) do
        local item = container:AddItem(fullType)
        if item == nil then
            table.insert(missing, fullType)
        elseif instanceof(item, "HandWeapon") and item:isRanged() then
            loadGun(item)
        end
    end
    for _, skill in ipairs(spec.audiobooks or {}) do
        local id = "TotalBlindness.Audiobook." .. skill
        local media = getZomboidRadio():getRecordedMedia():getMediaData(id)
        local disc = container:AddItem("Base.Disc_Retail")
        if media ~= nil and disc ~= nil then
            disc:setRecordedMediaData(media)
        else
            table.insert(missing, id)
        end
    end
    return missing
end

---Lays the bags on the player's square.
---@param player IsoPlayer
function TestKit.layBags(player)
    local square = player:getCurrentSquare()
    if square == nil then
        say(player, "no square under the player; bags not laid")
        return false
    end
    for _, spec in ipairs(TestKit.BAGS) do
        local bag = square:AddWorldInventoryItem(BAG_TYPE, 0.5, 0.5, 0)
        if bag == nil then
            say(player, "could not lay " .. spec.name)
        else
            bag:setName(spec.name)
            bag:setCustomName(true)
            local missing = fillBag(bag:getItemContainer(), spec)
            if #missing > 0 then
                print(TAG .. spec.name .. ": not created: " .. table.concat(missing, ", "))
            end
        end
    end
    say(player, #TestKit.BAGS .. " test bags at your feet (loot window)")
    print(TAG .. "bags laid at " .. square:getX() .. "," .. square:getY() .. "," .. square:getZ())
    return true
end

function TestKit.setGod(player, on)
    player:setGodMod(on)
    state(player).god = on
    say(player, "god mode " .. (on and "on" or "off"))
end

function TestKit.setLevel(player, level)
    local perk = Perks and Perks.Echolocation
    if perk == nil then
        say(player, "Perks.Echolocation is missing")
        return
    end
    -- as vanilla's debug stats panel (ISStatsAndBody)
    player:setPerkLevelDebug(perk, level)
    player:getXp():setXPToLevel(perk, level)
    say(player, "Echolocation " .. level)
end

function TestKit.option(name)
    local vars = SandboxVars and SandboxVars.TotalBlindness
    return vars and vars[name]
end

function TestKit.setOption(player, name, value)
    local ok, err = pcall(function()
        getSandboxOptions():set("TotalBlindness." .. name, value)
    end)
    if not ok then
        print(TAG .. "sandbox option " .. name .. " not saved: " .. tostring(err))
    end
    SandboxVars.TotalBlindness = SandboxVars.TotalBlindness or {}
    SandboxVars.TotalBlindness[name] = value
    say(player, name .. " = " .. tostring(value))
end

-- The mod's own serum module (design D18): the serums injected in this world, in world ModData.
local function serumModule()
    local ok, Serum = pcall(require, "TotalBlindness/Serum")
    return ok and type(Serum) == "table" and Serum.used ~= nil and Serum or nil
end

function TestKit.forgetInjections(player)
    local Serum = serumModule()
    if Serum == nil then
        say(player, "the mod's serum module has no injection count")
        return
    end
    Serum.setUsed(0)
    say(player, "the world's serum injections forgotten")
end

function TestKit.giveSerum(player)
    player:getInventory():AddItem("TotalBlindness.OpticNerveSerum")
    say(player, "a serum in your inventory")
end

-- addZombiesInOutfit's arguments as vanilla's horde spawner passes them (ISSpawnHordeUI:onSpawn).
function TestKit.spawnZombies(player, square, count, knockedDown, crawler)
    for _ = 1, count do
        addZombiesInOutfit(square:getX(), square:getY(), square:getZ(), 1, nil, nil, crawler, false, false,
            knockedDown, false, false, 1, false, 0, false, false)
    end
    say(player, count .. (crawler and " crawler" or (knockedDown and " knocked-down zombie" or " zombie"))
        .. (count > 1 and "s" or ""))
end

-- As vanilla's scenarios and getKey/repair commands (Trailer3Scenario_Building, VehicleCommands).
function TestKit.spawnCar(player, square)
    local car = addVehicleDebug("Base.CarNormal", IsoDirections.N, nil, square)
    if car == nil then
        say(player, "no car: the square is taken")
        return
    end
    car:repair()
    local tank = car:getPartById("GasTank")
    if tank ~= nil then
        tank:setContainerContentAmount(tank:getContainerCapacity())
    end
    local battery = car:getPartById("Battery")
    if battery ~= nil and battery:getInventoryItem() ~= nil then
        battery:getInventoryItem():setUsedDelta(1)
    end
    player:getInventory():AddItem(car:createVehicleKey())
    say(player, "car here, its key in your inventory")
end

local function clickedSquare(player, worldobjects)
    local object = worldobjects and worldobjects[1]
    return object ~= nil and object:getSquare() or player:getCurrentSquare()
end

local function number(value)
    if type(value) ~= "number" or value == math.floor(value) then
        return tostring(value)
    end
    local text = string.gsub(string.format("%.2f", value), "0+$", "")
    return text
end

local function subMenu(context, title)
    local option = context:addOption(title, nil, nil)
    local menu = ISContextMenu:getNew(context)
    context:addSubMenu(option, menu)
    return menu
end

local function onFillWorldObjectContextMenu(playerNum, context, worldobjects, test)
    if test then
        return
    end
    local player = getSpecificPlayer(playerNum)
    if player == nil or player:isDead() then
        return
    end
    local square = clickedSquare(player, worldobjects)
    local menu = subMenu(context, "Total Blindness test")

    local perk = Perks and Perks.Echolocation
    local now = perk and player:getPerkLevel(perk)
    local levels = subMenu(menu, "Echolocation level" .. (now and (": " .. now) or ""))
    for _, level in ipairs(TestKit.LEVELS) do
        levels:addOption(tostring(level) .. (level == now and "  (now)" or ""), player, TestKit.setLevel, level)
    end

    if square ~= nil then
        local zombies = subMenu(menu, "Zombies here")
        zombies:addOption("One", player, TestKit.spawnZombies, square, 1, false, false)
        zombies:addOption("Two (5e: two at once)", player, TestKit.spawnZombies, square, 2, false, false)
        zombies:addOption("One knocked down (5h: it gets up)", player, TestKit.spawnZombies, square, 1, true, false)
        zombies:addOption("One crawler (stays down)", player, TestKit.spawnZombies, square, 1, false, true)
        menu:addOption("Car here, key and full tank (5f)", player, TestKit.spawnCar, square)
    end

    menu:addOption("God mode: " .. (player:isGodMod() and "on, turn off" or "off, turn on"), player, TestKit.setGod,
        not player:isGodMod())

    local Serum = serumModule()
    local serum = subMenu(menu, "Serum (21)" .. (Serum and (": " .. Serum.used() .. " of "
        .. number(TestKit.option("SerumCount")) .. " injected in this world") or ""))
    serum:addOption("One in my inventory", player, TestKit.giveSerum)
    serum:addOption("Forget the world's injections", player, TestKit.forgetInjections)

    local options = subMenu(menu, "Sandbox, at once")
    for _, spec in ipairs(TestKit.OPTIONS) do
        local current = TestKit.option(spec.name)
        local values = subMenu(options, spec.label .. ": " .. number(current))
        for i, value in ipairs(spec.values) do
            values:addOption(number(value) .. (i == 1 and "  (default)" or "") .. (value == current and "  (now)" or ""),
                player, TestKit.setOption, spec.name, value)
        end
    end

    menu:addOption("Lay the test bags again", player, TestKit.layBags)
end

local function onGameStart()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player ~= nil and not player:isDead() then
            local data = state(player)
            if data.god == nil then
                data.god = true
            end
            player:setGodMod(data.god)
            if not data.bags then
                data.bags = TestKit.layBags(player)
            end
            print(TAG .. "player " .. i .. ": god mode " .. tostring(data.god) .. ", bags laid " .. tostring(data.bags))
        end
    end
end

Events.OnGameStart.Add(onGameStart)
Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
print(TAG .. "loaded")

return TestKit
