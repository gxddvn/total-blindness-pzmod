local EchoServer = require("TotalBlindness/EchoServer")

local tests = {}

function tests.a_client_cannot_claim_xp_faster_than_it_can_pulse()
    T.truthy(EchoServer.allowed(nil, 5000, 1000), "the first pulse")
    T.eq(EchoServer.allowed(5000, 5400, 1000), false, "too soon after the last")
    T.truthy(EchoServer.allowed(5000, 6000, 1000), "after the interval")
end

-- The pause between clicks is a server setting, 0.8 s by default (the owner, 2026-10-22): the server grants a click's
-- XP about that often, an automatic pulse's about as often as automatic mode may pulse, each kind on its own.
function tests.the_server_grants_each_kind_about_as_often_as_a_client_can_pulse_that_way()
    local BlindnessManager = require("TotalBlindness/BlindnessManager")
    local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
    local real = { isActive = BlindnessManager.isActive, grant = EcholocationSkill.grant, now = getTimestampMs,
        sandbox = SandboxVars }
    local clock, granted = 10000, {}
    BlindnessManager.isActive = function() return true end
    EcholocationSkill.grant = function(_, automatic) granted[#granted + 1] = automatic end
    getTimestampMs = function() return clock end
    SandboxVars = nil
    local ok, err = pcall(function()
        T.eq(EchoServer.minInterval(false), 600, "a click: three quarters of the 0.8 s pause (commands bunch up)")
        T.eq(EchoServer.minInterval(true), 375, "an automatic pulse: of the 0.5 s minimum")
        local player = {}
        local function command(automatic)
            EchoServer.onClientCommand(EcholocationSkill.COMMAND_MODULE, EcholocationSkill.COMMAND_XP, player,
                { automatic = automatic })
        end
        command(false)
        clock = clock + 800
        command(false)
        T.eq(#granted, 2, "clicks 0.8 s apart: both")
        clock = clock + 400
        command(false)
        T.eq(#granted, 2, "a click 0.4 s later: faster than a client can click")
        command(true)
        T.eq(#granted, 3, "an automatic pulse is counted apart")
        SandboxVars = { TotalBlindness = { EchoClickCooldown = 2 } }
        T.eq(EchoServer.minInterval(false), 1500, "the server's own pause")
    end)
    BlindnessManager.isActive, EcholocationSkill.grant, getTimestampMs, SandboxVars = real.isActive, real.grant,
        real.now, real.sandbox
    if not ok then
        error(err, 0)
    end
end

return tests
