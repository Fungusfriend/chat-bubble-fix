-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for the in-game test helper (tests/ingame/ChatBubbleFixTest), with stubs for the game API. Run
-- tests/run-tests.ps1.
local testsDir = (arg[0]:gsub("[/\\][^/\\]*$", ""))
local helperPath = testsDir .. "/ingame/ChatBubbleFixTest/42/media/lua/server/ChatBubbleFixTest/Cough.lua"

local passed, failed = 0, 0
local function check(name, ok)
    if ok then
        passed = passed + 1
        io.write("ok   ", name, "\n")
    else
        failed = failed + 1
        io.write("FAIL ", name, "\n")
    end
end

-- Stubs ---------------------------------------------------------------------
local handlers = {}
Events = { OnClientCommand = { Add = function(f) handlers[#handlers + 1] = f end } }
local printed = {}
print = (function(realPrint)
    return function(s)
        printed[#printed + 1] = s
        realPrint(s)
    end
end)(print)

-- BodyDamage as build 27379912 has it: TriggerSneezeCough() returns while the flag is above 0, else sets it (1
-- sneeze, 2 cough) and, on a server, sends the packet.
local function newBody(kind)
    local body = { active = 0, sent = 0, kind = kind or 2 }
    function body:setSneezeCoughActive(v) self.active = v end
    function body:IsSneezingCoughing() return self.active end
    function body:TriggerSneezeCough()
        if self.active > 0 then return end
        self.active = self.kind
        self.sent = self.sent + 1
    end
    return body
end
local function newPlayer(name, body)
    return { getUsername = function() return name end, getBodyDamage = function() return body end }
end

-- Tests ---------------------------------------------------------------------
local f = io.open(helperPath, "rb")
check("helper found: " .. helperPath, f ~= nil)
if f then f:close() end

local Helper = dofile(helperPath)
check("registers one OnClientCommand handler", #handlers == 1 and handlers[1] == Helper.onClientCommand)

local body = newBody(2)
local admin = newPlayer("admin", body)

check("ignores another module",
    Helper.onClientCommand("OtherMod", "cough", admin, {}) == false and body.sent == 0)
check("ignores another command",
    Helper.onClientCommand("ChatBubbleFixTest", "sneeze", admin, {}) == false and body.sent == 0)
check("ignores a nil player", Helper.onClientCommand("ChatBubbleFixTest", "cough", nil, {}) == false)

check("cough: handled", Helper.onClientCommand("ChatBubbleFixTest", "cough", admin, {}) == true)
check("cough: sends one cough", body.sent == 1)
check("cough: clears the flag after", body.active == 0)
check("cough: logs the player and kind", printed[#printed] == "[ChatBubbleFixTest] cough for admin: cough")

-- A flag left set (by an earlier client-side trigger, or a cough the server's timer started) doesn't block it.
body.active = 2
Helper.onClientCommand("ChatBubbleFixTest", "cough", admin, {})
check("stuck flag: still coughs", body.sent == 2 and body.active == 0)

local sneezer = newBody(1)
Helper.onClientCommand("ChatBubbleFixTest", "cough", newPlayer("tester2", sneezer), {})
check("sneeze: logged as a sneeze", printed[#printed] == "[ChatBubbleFixTest] cough for tester2: sneeze")

local muffled = newBody(4)
Helper.onClientCommand("ChatBubbleFixTest", "cough", newPlayer("admin", muffled), {})
check("muffled cough: logged by name", printed[#printed] == "[ChatBubbleFixTest] cough for admin: muffled cough")

local odd = newBody(7)
Helper.onClientCommand("ChatBubbleFixTest", "cough", newPlayer("admin", odd), {})
check("unknown kind: logged as its number", printed[#printed] == "[ChatBubbleFixTest] cough for admin: 7")

io.write(string.format("%d/%d passed\n", passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
