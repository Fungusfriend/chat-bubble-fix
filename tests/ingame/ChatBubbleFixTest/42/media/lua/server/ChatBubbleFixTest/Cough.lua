-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Test helper for TESTING.md case 16. It lives under tests\, not Contents\, so it never ships: copy it to the dev
-- profiles by hand (see TESTING.md, setup).
--
-- It makes the server cough or sneeze for the player who asks, which a client can't do (checked against build
-- 27379912): in multiplayer a client's BodyDamage.Update() returns at once for its own player, so colds and coughs run
-- only on the server, and only the server's BodyDamage.TriggerSneezeCough() sends SneezeCoughPacket to the other
-- clients, whose processClient draws the "Cough!" or "Ah-choo!" bubble with Say(). The same call on a client only
-- sets the local flag, which nothing clears there, so that player coughs again and again.
--
-- From the player's Lua console: sendClientCommand("ChatBubbleFixTest", "cough", {})
-- The server's console.txt logs: [ChatBubbleFixTest] cough for <username>: cough (or sneeze, muffled ...)

local Helper = {}
Helper.MODULE = "ChatBubbleFixTest"

-- BodyDamage.IsSneezingCoughing(): 1 sneeze, 2 cough, plus 2 when a tissue in hand muffles it.
Helper.KINDS = { "sneeze", "cough", "muffled sneeze", "muffled cough" }

function Helper.onClientCommand(module, command, player, args)
    if module ~= Helper.MODULE or command ~= "cough" or player == nil then
        return false
    end
    local body = player:getBodyDamage()
    -- TriggerSneezeCough() does nothing while the flag is above 0, and only UpdateCold() clears it, which needs a cold
    -- or the Smoker trait. Clear it before, so every command coughs, and after (the packet has gone by then), so the
    -- server's copy of the player doesn't keep coughing.
    body:setSneezeCoughActive(0)
    body:TriggerSneezeCough()
    local kind = body:IsSneezingCoughing()
    body:setSneezeCoughActive(0)
    print("[ChatBubbleFixTest] cough for " .. tostring(player:getUsername()) .. ": "
        .. tostring(Helper.KINDS[kind] or kind))
    return true
end

Events.OnClientCommand.Add(Helper.onClientCommand)

return Helper
