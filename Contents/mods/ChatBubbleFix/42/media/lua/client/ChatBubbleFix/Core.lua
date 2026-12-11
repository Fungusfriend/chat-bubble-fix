-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Shared namespace for Chat Bubble Fix. Other mods (such as a roleplay chat mod) can require
-- "ChatBubbleFix/Core" and use ChatBubbleFix.Bubbles / ChatBubbleFix.Text.

ChatBubbleFix = ChatBubbleFix or {}

ChatBubbleFix.VERSION = "0.1.0"

-- Set to false from another mod to turn off the vanilla stale-bubble repair. The public helpers keep working.
-- A chat mod that cancels vanilla's bubble (setOverHeadSpeech(false)) and draws its own doesn't need this: the
-- repair skips cancelled bubbles (StaleFix.lua).
if ChatBubbleFix.enabled == nil then
    ChatBubbleFix.enabled = true
end

-- Always printed to console.txt. For rare events worth seeing in a player's log, such as a repaired bubble.
function ChatBubbleFix.info(fmt, ...)
    print("[ChatBubbleFix] " .. string.format(fmt, ...))
end

-- Printed only in debug mode (-debug).
function ChatBubbleFix.log(fmt, ...)
    if isDebugEnabled() then
        ChatBubbleFix.info(fmt, ...)
    end
end

return ChatBubbleFix
