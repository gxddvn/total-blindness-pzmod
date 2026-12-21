local WorldLayer = require("TotalBlindness/WorldLayer")
local PlayerAvatar = require("TotalBlindness/PlayerAvatar")

local tests = {}

-- The game around the layer: players on the screen, the UI list, the progress bar and the zoom.
local function world(options)
    options = options or {}
    local players = options.players or { [0] = {} }
    getSpecificPlayer = function(index) return players[index] end
    local list = {}
    local bar = { y = 300, visible = options.barVisible ~= false }
    function bar:isVisible() return self.visible end
    function bar:getY() return self.y end
    function bar:setY(y) self.y = y end
    UIManager = {
        getUI = function()
            return { contains = function(_, object)
                for i = 1, #list do
                    if list[i] == object then return true end
                end
                return false
            end }
        end,
        getProgressBar = function() return bar end,
    }
    getCore = function() return { getZoom = function() return options.zoom or 1 end } end
    local made = {}
    if options.noElements then
        ISUIElement = nil
    else
        ISUIElement = { new = function(_, x, y, w, h)
            local javaObject = { visible = true }
            function javaObject:isVisible() return self.visible end
            function javaObject:setVisible(visible) self.visible = visible end
            local element = { x = x, y = y, w = w, h = h, javaObject = javaObject }
            function element:initialise() end
            function element:instantiate() end
            function element:setFollowGameWorld(follow) self.follows = follow end
            function element:setRenderThisPlayerOnly(index) self.onlyFor = index end
            function element:addToUIManager() list[#list + 1] = self.javaObject end
            function element:backMost() self.backMost = true end
            made[#made + 1] = element
            return element
        end }
    end
    WorldLayer._reset()
    local drawn = {}
    WorldLayer.add(function() drawn[#drawn + 1] = "world" end)
    return { drawn = drawn, made = made, list = list, bar = bar, players = players }
end

local function withOverhead(footY, top, fn)
    local real = PlayerAvatar.overhead
    PlayerAvatar.overhead = function() return footY, top end
    local ok, err = pcall(fn)
    PlayerAvatar.overhead = real
    if not ok then error(err, 0) end
end

function tests.the_bar_goes_up_only_as_far_as_the_head_needs()
    T.eq(WorldLayer.barShift(500, 340, 1), -38, "head 160 px up: 6 px over it is 38 above where the game puts it")
    T.eq(WorldLayer.barShift(500, 400, 1), 0, "a head under the game's place for it: the bar stays")
    T.eq(WorldLayer.barShift(500, 420, 2), -22, "zoomed out the game's place comes down with the figure")
end

function tests.without_the_text_pass_the_world_is_drawn_before_the_ui()
    local w = world({ noElements = true })
    WorldLayer.onPreUIDraw()
    T.eq(#w.drawn, 1, "drawn before the UI")
end

function tests.the_text_pass_draws_it_once_a_frame()
    local w = world()
    WorldLayer.onPreUIDraw()
    T.eq(#w.made, 1, "the element is made the first time it was missing")
    T.truthy(w.made[1].follows, "it follows the game world: drawn in the text pass")
    T.eq(w.made[1].onlyFor, 0, "for player 0")
    T.eq(w.made[1].w + w.made[1].h, 0, "0 by 0: it never takes the mouse")
    T.truthy(w.made[1].backMost, "under other world elements")
    WorldLayer.renderInPass()
    WorldLayer.onPreUIDraw()
    T.eq(#w.drawn, 2, "once before the element, then once in the pass: not again before the UI")
    WorldLayer.onPreUIDraw()
    T.eq(#w.drawn, 3, "a frame the pass missed is drawn before the UI")
    T.eq(#w.made, 1, "the element still in the list is not made again")
end

function tests.split_screen_keeps_drawing_before_the_ui()
    local w = world({ players = { [0] = {}, [1] = {} } })
    WorldLayer.renderInPass()
    T.eq(#w.drawn, 0, "the pass draws one player's view in its own coordinates: not used")
    WorldLayer.onPreUIDraw()
    T.eq(#w.drawn, 1, "drawn before the UI")
    T.eq(#w.made, 0, "no element for split screen")
end

function tests.a_hidden_interface_does_not_hide_the_world()
    local w = world()
    WorldLayer.onPreUIDraw()
    w.made[1].javaObject:setVisible(false) -- ISUIHandler.setVisibleAllUI(false) hides every element
    WorldLayer.onPreUIDraw()
    T.truthy(w.made[1].javaObject:isVisible(), "shown again")
    for i = #w.list, 1, -1 do w.list[i] = nil end -- the UI list cleared
    WorldLayer.onPreUIDraw()
    T.eq(#w.made, 2, "made again")
end

function tests.a_failing_step_in_the_pass_falls_back_for_good()
    local w = world()
    WorldLayer.add(function() error("boom") end)
    WorldLayer.renderInPass()
    pcall(WorldLayer.onPreUIDraw) -- the failing step fails there too, as it would have before; the game logs it
    T.eq(#w.drawn, 2, "the pass drew the first step, then it is drawn before the UI")
    pcall(WorldLayer.renderInPass)
    T.eq(#w.drawn, 2, "the pass is not tried again")
end

function tests.the_progress_bar_is_lifted_above_the_figure()
    local w = world()
    withOverhead(500, 340, function()
        WorldLayer.renderInPass()
    end)
    T.eq(w.bar.y, 262, "38 px up")
    w.bar.y, w.bar.visible = 300, false
    withOverhead(500, 340, WorldLayer.renderInPass)
    T.eq(w.bar.y, 300, "a hidden bar is left alone")
    w.bar.visible = true
    withOverhead(nil, nil, WorldLayer.renderInPass)
    T.eq(w.bar.y, 300, "no figure drawn: left where the game puts it")
end

return tests
