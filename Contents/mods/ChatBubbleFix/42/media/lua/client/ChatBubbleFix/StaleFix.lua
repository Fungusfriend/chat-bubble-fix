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
--
-- Other chat mods: a mod may cancel vanilla's bubble in its own OnAddMessage handler (setOverHeadSpeech(false))
-- and draw its own. Java then neither draws nor caches anything for that message. Handlers run in load order, so
-- this one may run first: it only queues the message, and checks it on the next tick, after every handler has run.
-- A message cancelled by then is skipped and leaves the copy alone, so such a mod needs no setting or flag.
-- The live player is looked up on that tick, not at the moment Java drew; the two differ only if the speaker's
-- object was replaced within that one tick.
--
-- Bubbles drawn with Say(): IsoGameCharacter.ProcessSay sends Say(line) (tag "default") through
-- ChatManager.showInfoMessage to SayChat.showMessage. That message isn't shown in chat, so OnAddMessage never fires,
-- but RangeBasedChat.showMessage still draws it through the same cache, on the cached object, not the one Say was
-- called on. Chat mods such as RPChat draw every bubble this way. SayHook.lua wraps Say for Lua callers and queues
-- those bubbles here, in order with the messages. Java calling Say itself (a remote player's sneeze or cough,
-- SneezeCoughPacket) can't be seen: if that is a speaker's first bubble since Init, the copy misses Java's binding,
-- which can cost repairs for that speaker until their object is replaced again, but never draws a second bubble.

require "ChatBubbleFix/Core"
require "ChatBubbleFix/Bubbles"

local Bubbles = ChatBubbleFix.Bubbles

local StaleFix = {}
ChatBubbleFix.StaleFix = StaleFix

-- username -> IsoPlayer the Java cache holds, or false where it holds null.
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

    pending[#pending + 1] = { msg = msg, kind = kind, author = author, range = range }
end

-- Called by SayHook.lua after Say() drew a bubble through the say chat. Java drew it like a say message, so it is
-- checked like one. Say() bubbles can't be cancelled.
function StaleFix.queueSay(author, text)
    if not ChatBubbleFix.enabled or not isClient() then return end
    if author == nil or author == "" or Bubbles.isLocalUsername(author) then return end
    pending[#pending + 1] = { kind = "say", author = author, range = sayRange, text = text }
end

-- One queued bubble, once every OnAddMessage handler has run.
local function check(p)
    local msg, kind, author = p.msg, p.kind, p.author
    -- Cancelled by another mod: Java didn't draw or cache it.
    if msg and not msg:isOverHeadSpeech() then return end

    local live = Bubbles.getLivePlayer(author)
    local cached = bound[author]

    if cached == nil then
        -- First message since Init: Java cached the object it found, the live one.
        bound[author] = live or false
        return
    end
    if cached and cached:isDead() then
        -- Java re-resolves a dead cached player.
        bound[author] = live or false
        return
    end
    if cached == live then return end   -- Java drew on the right object
    if live == nil then return end      -- nobody to draw on (Java's draw went nowhere too)

    -- Always logged (not only in debug mode): it's rare, and shows in a player's console.txt that the fix ran.
    ChatBubbleFix.info("redrawing %s bubble from %s: cached player is %s", kind, author,
        cached and "stale" or "null")
    Bubbles.show(live, msg and msg:getText() or p.text, { format = kind, range = p.range })
end

local function onTick()
    if #pending == 0 then return end
    local queued = pending
    pending = {}
    for i = 1, #queued do
        check(queued[i])
    end
end

-- RangeBasedChat.Init() runs in ChatManager.init, which then fires OnChatWindowInit.
-- (Init also runs from processJoinChatPacket during the same connect, right after.)
Events.OnChatWindowInit.Add(StaleFix.reset)
Events.OnAddMessage.Add(onAddMessage)
Events.OnTick.Add(onTick)

return StaleFix
