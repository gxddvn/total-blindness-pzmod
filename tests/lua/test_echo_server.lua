local EchoServer = require("TotalBlindness/EchoServer")

local tests = {}

function tests.a_client_cannot_claim_xp_faster_than_it_can_pulse()
    T.truthy(EchoServer.allowed(nil, 5000, 1000), "the first pulse")
    T.eq(EchoServer.allowed(5000, 5400, 1000), false, "too soon after the last")
    T.truthy(EchoServer.allowed(5000, 6000, 1000), "after the interval")
end

return tests
