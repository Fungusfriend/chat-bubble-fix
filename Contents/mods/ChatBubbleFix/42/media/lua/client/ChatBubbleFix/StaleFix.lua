-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Repairs vanilla say/shout bubbles that go to a stale player object.
--
-- The bug (build 42, zombie.chat.defaultChats.RangeBasedChat.showInSpeechBubble):
--   A static map caches username -> IsoPlayer the first time someone speaks. The entry is refreshed
--   only when the cached player is dead, and the map is cleared only by RangeBasedChat.Init()
--   (when the local player's chat is set up). When a remote player times out on this client
--   (no update for 5 s: teleport, this client lagging, walking out of range), GameClient.receivePlayerTimeout
--   removes the object, and the next update builds a new IsoPlayer. The cache keeps the old one, so
--   every later bubble from that player is added to an object that is never drawn.
--   Also, if someone's first message arrives before their player exists on this client, null is
--   cached and they never get bubbles.
--
-- The fix: Lua can't read or clear the private map, so this keeps a copy of it, following the same
-- rules. OnAddMessage fires (from ChatBase.showMessage) just before the Java code draws the bubble.
-- When the copy says Java will draw to a different object than the live one, this draws the bubble on
-- the live player. When the binding is good, it does nothing, so vanilla bubbles are untouched.

require "ChatBubbleFix/Core"
require "ChatBubbleFix/Bubbles"

local Bubbles = ChatBubbleFix.Bubbles

local StaleFix = {}
ChatBubbleFix.StaleFix = StaleFix

-- username -> IsoPlayer the Java cache holds, or false where it holds null.
local bound = {}

function StaleFix.reset()
    bound = {}
end

-- For debugging: what the copy thinks Java holds for a username.
function StaleFix.getBound(username)
    return bound[username]
end

local function onAddMessage(msg, tabID)
    if not ChatBubbleFix.enabled or not isClient() then return end
    if not msg:isOverHeadSpeech() then return end

    local chat = msg:getChat()
    if chat == nil then return end
    local kind = tostring(chat:getType())
    if Bubbles.FORMATS[kind] == nil then return end   -- say and shout only; radio draws its own way

    local author = msg:getAuthor()
    -- Java draws the local player's own messages on their own chat element, which is never stale.
    if author == nil or author == "" or Bubbles.isLocalUsername(author) then return end

    local live = Bubbles.getLivePlayer(author)
    local cached = bound[author]

    if cached == nil then
        -- First message since Init: Java caches whatever it finds now, which is this same object.
        bound[author] = live or false
        return
    end
    if cached and cached:isDead() then
        -- Java re-resolves a dead cached player.
        bound[author] = live or false
        return
    end
    if cached == live then return end   -- Java will draw on the right object
    if live == nil then return end      -- nobody to draw on (Java's draw goes nowhere too)

    -- Always logged (not only in debug mode): it's rare, and shows in a player's console.txt that the fix ran.
    ChatBubbleFix.info("redrawing %s bubble from %s: cached player is %s", kind, author,
        cached and "stale" or "null")
    Bubbles.show(live, msg:getText(), { format = kind, range = chat:getRange() })
end

-- RangeBasedChat.Init() runs in ChatManager.init, which then fires OnChatWindowInit.
-- (Init also runs from processJoinChatPacket during the same connect, right after.)
Events.OnChatWindowInit.Add(StaleFix.reset)
Events.OnAddMessage.Add(onAddMessage)

return StaleFix
