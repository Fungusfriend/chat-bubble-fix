-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Wraps IsoPlayer:Say() so the repair also sees bubbles that Lua code draws with Say(), such as every bubble
-- RPChat draws. Those go through the same stale cache as say messages but fire no OnAddMessage (StaleFix.lua header).
--
-- The wrapper always calls the original Say with the same arguments. It only looks at the call before and after,
-- inside pcall, so an error here never breaks a Say call. Java calling Say itself doesn't pass through here.
-- Checked against build 26486631, and again against 27379912 (IsoGameCharacter.Say / ProcessSay,
-- ChatManager.showInfoMessage, RangeBasedChat.showInSpeechBubble, ChatElement.addChatLine).

require "ChatBubbleFix/Core"
require "ChatBubbleFix/StaleFix"

local SayHook = ChatBubbleFix.SayHook or {}
ChatBubbleFix.SayHook = SayHook

-- Username of the remote speaker whose Say() bubble Java draws through the say chat's cache, or nil.
-- Say(line) does nothing for a zombie and uses the "default" tag; Say(line, r, g, b, font, range, tag) passes its
-- own. ProcessSay returns at once when conversation isn't allowed, and only the "default" tag goes through the say
-- chat.
function SayHook.speaker(player, ...)
    local n = select("#", ...)
    local tag
    if n == 1 then
        if player:isZombie() then return nil end
        tag = "default"
    elseif n == 7 then
        tag = select(7, ...)
    else
        return nil
    end
    if tag ~= "default" then return nil end
    if not player:isAllowConversation() then return nil end
    return player:getUsername()
end

-- ProcessSay stores the line it drew (after the profanity filter) as the speaker's last spoken line. `live` and
-- `before` are the live player and their say line from just before the original Say ran.
local function queue(player, author, line, live, before)
    ChatBubbleFix.StaleFix.queueSay(author, player:getLastSpokenLine() or line, live, before)
end

local warned = false
local function warn(err)
    if warned then return end
    warned = true
    ChatBubbleFix.info("Say hook error, bubbles drawn with Say() may not be repaired: %s", tostring(err))
end

-- Wraps Say in IsoPlayer's method table. Returns true if Say is wrapped.
function SayHook.install()
    local mt = __classmetatables and IsoPlayer and __classmetatables[IsoPlayer.class]
    local index = mt and mt.__index
    local original = index and index.Say
    if original == nil then
        ChatBubbleFix.info("IsoPlayer.Say not found: bubbles drawn with Say() won't be repaired")
        return false
    end
    if original == SayHook.wrapper then return true end   -- Lua reloaded: already wrapped

    SayHook.wrapper = function(self, ...)
        local ok, author = pcall(SayHook.speaker, self, ...)
        if not ok then warn(author) end
        if not ok or author == nil then return original(self, ...) end
        -- The live player's say line before Java draws, so the repair can tell where the bubble went.
        local okSeen, live, before = pcall(ChatBubbleFix.StaleFix.observe, author)
        if not okSeen then
            warn(live)
            live, before = nil, nil
        end
        original(self, ...)   -- returns nothing
        local okQueue, err = pcall(queue, self, author, (...), live, before)
        if not okQueue then warn(err) end
    end
    index.Say = SayHook.wrapper
    return true
end

SayHook.install()

return SayHook
