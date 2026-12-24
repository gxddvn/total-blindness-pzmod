-- A new Sandbox world and its character, straight from the main menu (what the menu's screens do in the end:
-- client/OptionScreens/NewGameScreen.lua, CharacterCreationMain.lua, DebugUIs/DebugScenarios.lua). pz.py puts the
-- table `spec` in front: { name, x, y, z, sandbox = { option = value } }.
local main = MainScreen.instance
if main == nil or main.inGame then
    error("not in the main menu")
end
local world = getWorld()
world:setGameMode(GameMode.SANDBOX)
main:setDefaultSandboxVars()
local options = getSandboxOptions()
for name, value in pairs(spec.sandbox) do
    local option = options:getOptionByName(name)
    if option == nil then
        error("no sandbox option " .. name)
    end
    option:setValue(value)
end
options:toLua()
world:setMap("Muldraugh, KY")
world:setLuaPosX(spec.x)
world:setLuaPosY(spec.y)
world:setLuaPosZ(spec.z)
main.desc = SurvivorFactory.CreateSurvivor()
world:setWorld(spec.name)
createWorld(spec.name)
GameWindow.doRenderEvent(false)
forceChangeState(LoadingQueueState.new())
return "loading " .. spec.name
