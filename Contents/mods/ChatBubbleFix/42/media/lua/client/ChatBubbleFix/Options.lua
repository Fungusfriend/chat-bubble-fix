-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Per-player options, on the Chat Bubble Fix page of Options > Mods (PZAPI.ModOptions, build 42).
-- The game saves them in the player's own profile (GameFile.MOD_OPTIONS), so a change affects only that player's
-- game, on every server, and needs no server restart. Values are read each time they're needed, so a change takes
-- effect as soon as the player applies it.
-- Checked against build 27379912 (client/PZAPI/ModOptions.lua; MainOptions:addModOptionsPanel loads the saved
-- values when the in-game options screen is built, at OnGameStart, after this file has run).

require "ChatBubbleFix/Core"

local Options = {}
ChatBubbleFix.Options = Options

Options.ID = "ChatBubbleFix"

local logRedraws = nil

-- Adds the options page. Returns true if Options > Mods is available.
function Options.install()
    local api = PZAPI and PZAPI.ModOptions
    logRedraws = nil
    if api == nil then
        ChatBubbleFix.info("Options > Mods not available: the \"Log repaired bubbles\" option is missing")
        return false
    end
    -- Lua reloaded without the game's own files: the page is still there.
    local page = api:getOptions(Options.ID)
    if page == nil then
        page = api:create(Options.ID, "UI_ChatBubbleFix_Options")
        page:addTickBox("LogRedraws", "UI_ChatBubbleFix_LogRedraws", false, "UI_ChatBubbleFix_LogRedraws_tooltip")
    end
    logRedraws = page:getOption("LogRedraws")
    return true
end

-- The "Log repaired bubbles" tick box: off by default.
function Options.logRedraws()
    return logRedraws ~= nil and logRedraws:getValue() == true
end

Options.install()

return Options
