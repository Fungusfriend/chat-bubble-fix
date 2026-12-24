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
-- The fix: Lua can't read or clear the private map, so this checks where each bubble went. OnAddMessage fires (from
-- ChatBase.showMessage) just before the Java code draws the bubble; this notes the live player's say line then, and
-- checks it on the next tick. Java draws with ChatElement.addChatLine, which sets the object's say line to the
-- bubble's text (ChatUtility.parseStringForChatBubble, ported in Text.lua) when a local player is in range
-- (checked against build 27379912). So:
--   - The live player's say line changed to new text: Java drew on the live player. Nothing to do.
--   - It's gone (nil): the bubble the live player showed before expired after it was noted (ChatElement.updateChatLines
--     runs between the two). A draw always sets text, so Java didn't draw there: the same as unchanged, below.
--   - It didn't change: Java drew on another object (stale, or none), or the viewer is out of range. This draws the
--     bubble on the live player; out of range, the game drops that draw the same way. When the copy below says Java
--     holds the live player, the bubble was out of range, so it isn't redrawn (or logged).
--   - The new text equals the live player's say line already: the check can't tell, so the copy decides.
-- The copy of the map follows Java's rules (first message binds, a dead entry is looked up again), corrected by what
-- the check sees. A bubble Java draws by itself, such as a remote player's cough, can bind Java's entry without the
-- copy knowing; the check still catches the bubbles that go to a stale object after it. The copy alone can be wrong
-- when another mod draws on the same live player in the same tick as a vanilla bubble, which the check would take
-- for Java's draw.
--
-- Other chat mods: a mod may cancel vanilla's bubble in its own OnAddMessage handler (setOverHeadSpeech(false))
-- and draw its own. Java then neither draws nor caches anything for that message. Handlers run in load order, so
-- this one may run first: it only queues the message, and checks it on the next tick, after every handler has run.
-- A message cancelled by then is skipped and leaves the copy alone, so such a mod needs no setting or flag.
-- The live player is looked up again on that tick; if the speaker's object was replaced within that one tick, the
-- check can't use the noted say line and the copy decides.
--
-- Bubbles drawn with Say(): IsoGameCharacter.ProcessSay sends Say(line) (tag "default") through
-- ChatManager.showInfoMessage to SayChat.showMessage. That message isn't shown in chat, so OnAddMessage never fires,
-- but RangeBasedChat.showMessage still draws it through the same cache, on the cached object, not the one Say was
-- called on. Chat mods such as RPChat draw every bubble this way. SayHook.lua wraps Say for Lua callers, notes the
-- live player's say line before the original Say runs, and queues those bubbles here, in order with the messages.
-- Java calling Say itself (a remote player's sneeze or cough, SneezeCoughPacket) can't be seen, so that bubble isn't
-- repaired.

require "ChatBubbleFix/Core"
require "ChatBubbleFix/Options"
require "ChatBubbleFix/Text"
require "ChatBubbleFix/Bubbles"

local Bubbles = ChatBubbleFix.Bubbles

local StaleFix = {}
ChatBubbleFix.StaleFix = StaleFix

-- In the copy: Java holds an object that isn't the live one, but which one isn't known.
StaleFix.OTHER = setmetatable({}, { __tostring = function() return "another object" end })
local OTHER = StaleFix.OTHER

-- username -> IsoPlayer the Java cache holds, false where it holds null, or OTHER.
local bound = {}
-- Say/shout messages and Say() bubbles from remote players, waiting for the next tick.
local pending = {}
-- Range of the say chat, from the last say message seen: a Say() bubble comes with no chat object. Until a say
-- message arrives, Bubbles.FORMATS.say.range is used.
local sayRange = nil

-- Java's Init clears its cache, so bubbles queued before it are dropped too.
function StaleFix.reset()
    bound = {}
    pending = {}
end

-- For debugging: what the copy thinks Java holds for a username.
function StaleFix.getBound(username)
    return bound[username]
end

-- The live player for a username and their say line, read just before Java draws a bubble for them.
function StaleFix.observe(author)
    local live = Bubbles.getLivePlayer(author)
    if live == nil then return nil, nil end
    return live, live:getSayLine()
end

local function onAddMessage(msg, tabID)
    if not ChatBubbleFix.enabled or not isClient() then return end

    local chat = msg:getChat()
    if chat == nil then return end
    local kind = tostring(chat:getType())
    if Bubbles.FORMATS[kind] == nil then return end   -- say and shout only; radio draws its own way

    local range = chat:getRange()
    if kind == "say" then sayRange = range end   -- also from cancelled messages: the chat's range is the same
    if not msg:isOverHeadSpeech() then return end

    local author = msg:getAuthor()
    -- Java draws the local player's own messages on their own chat element, which is never stale.
    if author == nil or author == "" or Bubbles.isLocalUsername(author) then return end

    local live, before = StaleFix.observe(author)
    pending[#pending + 1] = { msg = msg, kind = kind, author = author, range = range, live = live, before = before }
end

-- Called by SayHook.lua after Say() drew a bubble through the say chat, with the live player and their say line
-- from just before (nil if they couldn't be read). Java drew it like a say message, so it is checked like one.
-- Say() bubbles can't be cancelled.
function StaleFix.queueSay(author, text, live, before)
    if not ChatBubbleFix.enabled or not isClient() then return end
    if author == nil or author == "" or Bubbles.isLocalUsername(author) then return end
    pending[#pending + 1] = { kind = "say", author = author, range = sayRange, text = text, live = live,
                              before = before }
end

local function redraw(p, live, cached, text)
    if ChatBubbleFix.logRedraws() then
        ChatBubbleFix.info("redrawing %s bubble from %s: cached player is %s", p.kind, p.author,
            cached == false and "null" or "stale")
    end
    Bubbles.show(live, text, { format = p.kind, range = p.range })
end

-- One queued bubble, once every OnAddMessage handler has run. `after` is the live player's say line right after
-- Java drew this bubble.
local function check(p, after)
    local msg, author = p.msg, p.author
    -- Cancelled by another mod: Java didn't draw or cache it.
    if msg and not msg:isOverHeadSpeech() then return end

    local live = Bubbles.getLivePlayer(author)
    local cached = bound[author]
    if live == nil then
        -- Nobody to draw on (Java's draw went nowhere too). A first message finds no player, so Java caches null.
        if cached == nil then bound[author] = false end
        return
    end
    local text = msg and msg:getText() or p.text

    if p.live == live then
        if after ~= nil and after ~= p.before then
            bound[author] = live   -- Java drew on the live player
            return
        end
        if after == nil or p.before ~= ChatBubbleFix.Text.parseForBubble(text) then
            -- Java didn't draw on the live player. No say line: their old bubble expired in between.
            if cached == live then return end   -- out of range: Java holds the right player
            if cached == nil then bound[author] = OTHER end
            redraw(p, live, cached, text)
            return
        end
        -- The live player already shows this text: the check can't tell, so the copy decides.
    end

    if cached == nil then
        -- First message since Init: Java cached the object it found, the live one.
        bound[author] = live
        return
    end
    if cached ~= OTHER and cached and cached:isDead() then
        -- Java re-resolves a dead cached player.
        bound[author] = live
        return
    end
    if cached == live then return end   -- Java drew on the right object
    redraw(p, live, cached, text)
end

-- The live player's say line right after Java drew queued bubble i: the line noted before the speaker's next queued
-- bubble on the same object, or, for the last one, the line now.
local function afterDraw(queued, i)
    local p = queued[i]
    if p.live == nil then return nil end
    for j = i + 1, #queued do
        if queued[j].live == p.live then return queued[j].before end
    end
    return p.live:getSayLine()
end

local function onTick()
    if #pending == 0 then return end
    local queued = pending
    pending = {}
    -- Read every say line before any redraw, which sets the line too.
    local after = {}
    for i = 1, #queued do
        after[i] = afterDraw(queued, i)
    end
    for i = 1, #queued do
        check(queued[i], after[i])
    end
end

-- RangeBasedChat.Init() runs in ChatManager.init, which then fires OnChatWindowInit.
-- (Init also runs from processJoinChatPacket during the same connect, right after.)
Events.OnChatWindowInit.Add(StaleFix.reset)
Events.OnAddMessage.Add(onAddMessage)
Events.OnTick.Add(onTick)

return StaleFix
