-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Shared namespace for Chat Bubble Fix. Other mods (such as a roleplay chat mod) can require
-- "ChatBubbleFix/Core" and use ChatBubbleFix.Bubbles / ChatBubbleFix.Text.

ChatBubbleFix = ChatBubbleFix or {}

ChatBubbleFix.VERSION = "1.1.2"   -- same as modversion= in mod.info (tests/test_modversion.lua checks)

-- Set to false from another mod to turn off the vanilla stale-bubble repair. The public helpers keep working.
-- A chat mod that cancels vanilla's bubble (setOverHeadSpeech(false)) and draws its own doesn't need this: the
-- repair skips cancelled bubbles (StaleFix.lua).
if ChatBubbleFix.enabled == nil then
    ChatBubbleFix.enabled = true
end

-- Always printed to console.txt. For rare events worth seeing in a player's log, such as a broken hook.
function ChatBubbleFix.info(fmt, ...)
    print("[ChatBubbleFix] " .. string.format(fmt, ...))
end

-- Printed only in debug mode (-debug).
function ChatBubbleFix.log(fmt, ...)
    if isDebugEnabled() then
        ChatBubbleFix.info(fmt, ...)
    end
end

-- Whether to log each repaired bubble: the player's "Log repaired bubbles" option in Options > Mods (Options.lua,
-- default off), or debug mode. Off by default because a busy server repairs many bubbles, and chat mods that draw
-- typing indicators as bubbles can repair several a second. Ordinary players can't join with -debug, so tests
-- tick the option.
function ChatBubbleFix.logRedraws()
    local options = ChatBubbleFix.Options
    return (options ~= nil and options.logRedraws()) or isDebugEnabled()
end

return ChatBubbleFix
