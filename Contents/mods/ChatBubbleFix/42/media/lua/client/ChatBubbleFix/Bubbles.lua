-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Draws overhead speech bubbles on the player object the client currently has for a username.
--
-- Use this instead of keeping IsoPlayer references across frames: in multiplayer the client throws a
-- remote player's object away when it hears nothing from them for 5 s (GameClient.REMOTE_PLAYER_TIMEOUT)
-- and builds a new one when they come back. A bubble added to the old object is never drawn.

require "ChatBubbleFix/Core"
require "ChatBubbleFix/Text"

local Bubbles = {}
ChatBubbleFix.Bubbles = Bubbles

-- Vanilla chat settings for overhead bubbles (SayChat / ShoutChat.getDefaultSettings, build 42).
-- The server sends these with each chat, but the getters are protected, so they're copied here.
-- Range is read from the chat object when there is one.
Bubbles.FORMATS = {
    say = {
        range = 30, bbcode = true, images = true, icons = true,
        colors = true, fonts = false, equalizeHeights = true,
    },
    shout = {
        range = 60, bbcode = false, images = false, icons = false,
        colors = false, fonts = false, equalizeHeights = true,
    },
}

Bubbles.CUSTOM_TAG = "default"

-- The player object the client has now for this username, or nil.
function Bubbles.getLivePlayer(username)
    if username == nil or username == "" then return nil end
    if isClient() then
        local p = getPlayerFromUsername(username)
        if p then return p end
    end
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p and p:getUsername() == username then return p end
    end
    return nil
end

function Bubbles.isLocalUsername(username)
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p and p:getUsername() and string.lower(p:getUsername()) == string.lower(username) then
            return true
        end
    end
    return false
end

-- Show a bubble over a player.
--   target: IsoPlayer or username. A player object is re-resolved by username, so a stale one is fine.
--   text:   chat text. Vanilla bubble markup (*red*, *axe*) is applied unless opts.raw is true.
--   opts (all optional):
--     format  "say" (default) or "shout", or a table shaped like Bubbles.FORMATS entries
--     range   hearing range in tiles (default: the format's)
--     r, g, b colour 0..1 (default: the speaker's speak colour)
--     font    UIFont (default: as vanilla picks)
--     tag     custom tag (default "default")
--     raw     true to skip vanilla markup parsing
-- Returns true if a live player was found. Range and the Deaf trait are still applied by the game.
function Bubbles.show(target, text, opts)
    opts = opts or {}
    local username = target
    if type(target) ~= "string" then
        username = target and target:getUsername() or nil
    end
    local player = Bubbles.getLivePlayer(username)
    if player == nil then return false end

    local fmt = opts.format
    if fmt == nil or type(fmt) == "string" then
        fmt = Bubbles.FORMATS[fmt or "say"] or Bubbles.FORMATS.say
    end

    local line = opts.raw and (text or "") or ChatBubbleFix.Text.parseForBubble(text)

    local r, g, b = opts.r, opts.g, opts.b
    if r == nil or g == nil or b == nil then
        local c = player:getSpeakColour()
        r, g, b = c:getRedFloat(), c:getGreenFloat(), c:getBlueFloat()
    end

    player:addLineChatElement(line, r, g, b,
        opts.font or ChatBubbleFix.Text.selectFont(line),
        opts.range or fmt.range,
        opts.tag or Bubbles.CUSTOM_TAG,
        fmt.bbcode, fmt.images, fmt.icons, fmt.colors, fmt.fonts, fmt.equalizeHeights)
    return true
end

return Bubbles
