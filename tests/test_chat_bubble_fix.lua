-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Offline tests for ChatBubbleFix: LuaJIT with stubs for the game API. Run tests/run-tests.ps1.
local root = arg[1]
package.path = root .. "/?.lua;" .. package.path

-- Stubs ---------------------------------------------------------------------
local colorTable = { red = {255, 0, 0}, blue = {0, 0, 255} }
local function mkColor(t)
    return { getRed = function() return t[1] end, getGreen = function() return t[2] end,
             getBlue = function() return t[3] end,
             getRedFloat = function() return t[1] / 255 end, getGreenFloat = function() return t[2] / 255 end,
             getBlueFloat = function() return t[3] / 255 end }
end
Colors = {
    ColorExists = function(s) return colorTable[string.lower(s)] ~= nil end,
    GetColorByName = function(s) return mkColor(colorTable[string.lower(s)]) end,
}
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end
local function item(icon) return { getIcon = function() return icon end } end
getScriptManager = function()
    return { getAllItems = function() return list({ item("Axe"), item("Item_Hammer"), item("NoTex") }) end }
end
getTexture = function(n) if n == "Item_NoTex" then return nil end return {} end
-- Client B (an ordinary player) runs without -debug, so test with debug mode off.
isDebugEnabled = function() return false end
-- Options > Mods (client/PZAPI/ModOptions.lua, build 27379912): pages by id, tick boxes holding their value. The
-- game sets a saved value when it builds the options screen; tests set option.value directly.
local function newModOptions()
    local api = { Dict = {}, created = 0 }
    function api:create(id, name)
        local page = { modOptionsID = id, name = name, dict = {} }
        function page:addTickBox(optId, optName, value, tooltip)
            local o = { type = "tickbox", id = optId, name = optName, value = value, tooltip = tooltip }
            o.getValue = function(s) return s.value end
            self.dict[optId] = o
            return o
        end
        function page:getOption(optId) return self.dict[optId] end
        self.Dict[id] = page
        self.created = self.created + 1
        return page
    end
    function api:getOptions(id) return self.Dict[id] end
    return api
end
PZAPI = { ModOptions = newModOptions() }
local printed = {}
local realPrint = print
print = function(s) printed[#printed + 1] = s; realPrint(s) end
-- The mod's console lines printed since index `from` (the test's own ok/FAIL lines go through print too).
local function modLines(from)
    local n = 0
    for i = from + 1, #printed do
        if printed[i]:find("[ChatBubbleFix]", 1, true) == 1 then n = n + 1 end
    end
    return n
end
UIFont = { Dialogue = "Dialogue", Medium = "Medium" }
local handlers = {}
Events = setmetatable({}, { __index = function(t, k)
    local e = { Add = function(f) handlers[k] = f end }
    rawset(t, k, e); return e end })

local clientMode = true
isClient = function() return clientMode end
local players = {}       -- username -> current object
local localPlayer = nil
getPlayerFromUsername = function(u) return players[u] end
getNumActivePlayers = function() return 1 end
getSpecificPlayer = function(i) return localPlayer end
local drawn = {}
local function mkPlayer(name)
    local p = { name = name, dead = false }
    p.getUsername = function() return name end
    p.isDead = function() return p.dead end
    p.getSpeakColour = function() return mkColor({255, 255, 255}) end
    -- ChatElement.addChatLine sets the say line only when a local player is in range (p.inRange; true unless set).
    p.addLineChatElement = function(self, line, ...)
        drawn[#drawn + 1] = { obj = self, line = line, args = { ... } }
        if self.inRange ~= false then self.sayLine = line end
    end
    p.getSayLine = function() return p.sayLine end
    p.allowConversation = true
    p.isAllowConversation = function() return p.allowConversation end
    p.zombie = false
    p.isZombie = function() return p.zombie end
    p.getLastSpokenLine = function() return p.lastSpoken end
    return p
end
-- The game's own bubble draw (RangeBasedChat.showInSpeechBubble, build 27379912), for a remote author: the cache
-- binds the player found on the first message, looks a dead one up again, and is cleared by Init. The bubble goes to
-- the cached object, never into `drawn`, and sets that object's say line to the parsed text when in range.
local javaCache = {}
local function javaShow(author, text)
    if author == "me" then return end   -- the local player's bubbles go to their own chat element
    if javaCache[author] == nil then javaCache[author] = players[author] or false end
    local obj = javaCache[author]
    if obj and obj.dead then
        obj = players[author] or false
        javaCache[author] = obj
    end
    if obj and obj.inRange ~= false then obj.sayLine = ChatBubbleFix.Text.parseForBubble(text) end
end
-- IsoPlayer's Lua method table. The game's Say: ProcessSay stores the line it drew as the last spoken line, and
-- the "default" tag draws through the say chat's cache.
local sayCalls = {}
local function gameSay(self, ...)
    local n = select("#", ...)
    sayCalls[#sayCalls + 1] = { obj = self, n = n, args = { ... } }
    if n == 1 and self.zombie then return end
    if not self.allowConversation then return end
    self.lastSpoken = "filtered:" .. tostring((...))
    if n == 1 or select(7, ...) == "default" then javaShow(self:getUsername(), self.lastSpoken) end
end
IsoPlayer = { class = "IsoPlayer.class" }
local playerIndex = { Say = gameSay }
__classmetatables = { ["IsoPlayer.class"] = { __index = playerIndex } }

-- Load ---------------------------------------------------------------------
require "ChatBubbleFix/Core"
require "ChatBubbleFix/Text"
require "ChatBubbleFix/Bubbles"
require "ChatBubbleFix/StaleFix"
require "ChatBubbleFix/SayHook"
local T = ChatBubbleFix.Text

local fails = 0
local function eq(name, got, want)
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n  got:  %q\n  want: %q"):format(name, tostring(got), tostring(want)))
    else
        print("ok   " .. name)
    end
end

-- Parser: expected values traced by hand from the Java bytecode -----------------
eq("plain", T.parseForBubble("hello there"), "hello there")
eq("br and cdt stripped", T.parseForBubble("a[br/]b[cdt=c"), "abc")
eq("named color", T.parseForBubble("*red*hot"), "[col=255,0,0]hot")
eq("color switch", T.parseForBubble("*red*a*blue*b"), "[col=255,0,0]a[/][col=0,0,255]b")
eq("rgb color", T.parseForBubble("*10,20,30*x"), "[col=10,20,30]x")
eq("rgb out of range", T.parseForBubble("*10,20,300*x"), "*10,20,300*x")
eq("rgb trailing empty", T.parseForBubble("*1,2,*x"), "*1,2,*x")
eq("icon", T.parseForBubble("an *axe* here"), "an [img=Axe] here")
eq("icon with Item_ prefix in script", T.parseForBubble("*hammer*"), "[img=Hammer]")
eq("icon closes color", T.parseForBubble("*red*a*axe*b"), "[col=255,0,0]a[/][img=Axe]b")
eq("missing texture is text", T.parseForBubble("*notex*"), "*notex*")
eq("music", T.parseForBubble("*MUSIC*"), "[img=music]")
eq("emote asterisks kept", T.parseForBubble("*waves* hi"), "*waves* hi")
eq("unclosed", T.parseForBubble("hi *there"), "hi *there")
eq("lone star at end", T.parseForBubble("hi*"), "hi*")
eq("open color closed only at unclosed end", T.parseForBubble("*red*a*b"), "[col=255,0,0]a*b[/]")
eq("open color not closed when balanced", T.parseForBubble("*red*a"), "[col=255,0,0]a")
local many = string.rep("*axe*", 11)
eq("image cap 10", T.parseForBubble(many), string.rep("[img=Axe]", 10) .. "*axe*")
eq("font ascii", T.selectFont("hello"), "Dialogue")

-- Stale binding mirror -----------------------------------------------------------
localPlayer = mkPlayer("me")
players.me = localPlayer
local bob1 = mkPlayer("bob")
players.bob = bob1
-- A message as Java sends it. m.cancel() is what another chat mod's handler does: setOverHeadSpeech(false).
local function msg(author, text, kind, range)
    local overHead = true
    return {
        isOverHeadSpeech = function() return overHead end,
        cancel = function() overHead = false end,
        getChat = function() return { getType = function() return kind or "say" end,
                                      getRange = function() return range or (kind == "shout" and 60 or 30) end } end,
        getAuthor = function() return author end,
        getText = function() return text end,
    }
end
-- Java fires OnAddMessage, then draws the say or shout bubble unless a handler cancelled it.
local function addMsg(m, tab)
    handlers.OnAddMessage(m, tab)
    local kind = m.getChat():getType()
    if m.isOverHeadSpeech() and (kind == "say" or kind == "shout") then javaShow(m.getAuthor(), m.getText()) end
end
-- The repair runs on the next tick.
local function fire(m, tab)
    addMsg(m, tab)
    handlers.OnTick()
end
-- Connecting: RangeBasedChat.Init() clears Java's cache, then OnChatWindowInit fires.
local function init()
    javaCache = {}
    handlers.OnChatWindowInit()
end
init()

fire(msg("bob", "first"), 0);              eq("first msg binds, no redraw", #drawn, 0)
fire(msg("bob", "second"), 0);             eq("same object, no redraw", #drawn, 0)
local bob2 = mkPlayer("bob"); players.bob = bob2   -- timeout + rebuild
local printedBefore = #printed
fire(msg("bob", "*red*after"), 0);         eq("stale -> redraw", #drawn, 1)
eq("redraw not logged by default", modLines(printedBefore), 0)
eq("redraw on live object", drawn[1] and drawn[1].obj == bob2, true)
eq("redraw parsed", drawn[1] and drawn[1].line, "[col=255,0,0]after")
eq("say range", drawn[1] and drawn[1].args[5], 30)
-- The "Log repaired bubbles" tick box on the Chat Bubble Fix page of Options > Mods.
local page = PZAPI.ModOptions:getOptions("ChatBubbleFix")
local logOption = page and page:getOption("LogRedraws")
eq("options page added", page ~= nil, true)
eq("options page title", page and page.name, "UI_ChatBubbleFix_Options")
eq("tick box name", logOption and logOption.name, "UI_ChatBubbleFix_LogRedraws")
eq("tick box tooltip", logOption and logOption.tooltip, "UI_ChatBubbleFix_LogRedraws_tooltip")
eq("tick box off by default", logOption and logOption.value, false)
logOption.value = true
printedBefore = #printed
fire(msg("bob", "shout!", "shout"), 0);    eq("still stale, shout redraw", #drawn, 2)
eq("redraw logged with the option ticked", printed[printedBefore + 1],
   "[ChatBubbleFix] redrawing shout bubble from bob: cached player is stale")
eq("option ticked: one line per redraw", modLines(printedBefore), 1)
-- The switch itself: the tick box, or debug mode.
logOption.value = false
eq("option off: no redraw log", ChatBubbleFix.logRedraws(), false)
isDebugEnabled = function() return true end
eq("debug mode: redraw log", ChatBubbleFix.logRedraws(), true)
isDebugEnabled = function() return false end
-- Lua reloaded without the game's own files: the page is reused, not added twice, and keeps the player's value.
logOption.value = true
eq("reinstall: options available", ChatBubbleFix.Options.install(), true)
eq("reinstall: no second page", PZAPI.ModOptions.created, 1)
eq("reinstall: value kept", ChatBubbleFix.logRedraws(), true)
-- No Options > Mods (the API gone in a game update): no redraw log, no error, one console line.
local savedApi = PZAPI
PZAPI = nil
printedBefore = #printed
eq("no PZAPI: install returns false", ChatBubbleFix.Options.install(), false)
eq("no PZAPI: says the option is missing", printed[printedBefore + 1] ~= nil
   and printed[printedBefore + 1]:find("option is missing", 1, true) ~= nil, true)
eq("no PZAPI: no redraw log, no error", ChatBubbleFix.logRedraws(), false)
PZAPI = savedApi
eq("API back: install returns true", ChatBubbleFix.Options.install(), true)
eq("API back: option ticked again", ChatBubbleFix.logRedraws(), true)
eq("shout range", drawn[2].args[5], 60)
eq("shout bbcode off", drawn[2].args[7], false)
fire(msg("me", "mine"), 0);                eq("local author ignored", #drawn, 2)
fire(msg("bob", "radio", "radio"), 0);     eq("radio ignored", #drawn, 2)
players.bob = nil
fire(msg("bob", "gone"), 0);               eq("no live player, no draw", #drawn, 2)
players.bob = bob2
bob1.dead = true
fire(msg("bob", "rebind"), 0);             eq("dead cached rebinds, no draw", #drawn, 2)
fire(msg("bob", "ok"), 0);                 eq("after rebind, no draw", #drawn, 2)
-- null cached case
players.carl = nil
fire(msg("carl", "early"), 0);             eq("null cached, no draw", #drawn, 2)
players.carl = mkPlayer("carl")
fire(msg("carl", "later"), 0);             eq("null cached then live -> redraw", #drawn, 3)
init()
fire(msg("carl", "x"), 0);                 eq("reset rebinds", #drawn, 3)
ChatBubbleFix.enabled = false
players.carl = mkPlayer("carl")
fire(msg("carl", "y"), 0);                 eq("disabled flag", #drawn, 3)
ChatBubbleFix.enabled = true

-- Another chat mod cancels the bubble -------------------------------------------
init()
local before = #drawn
local dan1 = mkPlayer("dan"); players.dan = dan1
fire(msg("dan", "bind"), 0)
local dan2 = mkPlayer("dan"); players.dan = dan2   -- stale now
local m = msg("dan", "cancelled after")
handlers.OnAddMessage(m, 0)                         -- this handler runs first
m.cancel()                                          -- the other mod's handler runs after
handlers.OnTick()
eq("cancelled after queueing: no redraw", #drawn, before)
m = msg("dan", "cancelled before"); m.cancel()
fire(m, 0);                                eq("cancelled before: no redraw", #drawn, before)
fire(msg("dan", "not cancelled"), 0);      eq("still repairs uncancelled", #drawn, before + 1)
-- A cancelled first message doesn't bind (Java cached nothing).
init()
before = #drawn
local eve1 = mkPlayer("eve"); players.eve = eve1
m = msg("eve", "cancelled first"); handlers.OnAddMessage(m, 0); m.cancel(); handlers.OnTick()
eq("cancelled first msg doesn't bind", ChatBubbleFix.StaleFix.getBound("eve"), nil)
players.eve = mkPlayer("eve")
fire(msg("eve", "first real"), 0);         eq("first real msg binds, no redraw", #drawn, before)
-- Messages queued before Init are dropped.
init()
players.eve = mkPlayer("eve")
handlers.OnAddMessage(msg("eve", "queued"), 0)
init()
handlers.OnTick()
eq("queued before Init dropped", ChatBubbleFix.StaleFix.getBound("eve"), nil)
-- Two messages in one tick: the first binds, the second sees the binding.
local fay = mkPlayer("fay"); players.fay = fay
addMsg(msg("fay", "a"), 0)
addMsg(msg("fay", "b"), 0)
handlers.OnTick()
eq("same tick, no redraw", #drawn, before)
eq("same tick binds", ChatBubbleFix.StaleFix.getBound("fay") == fay, true)

-- The live player's say line: where Java drew ---------------------------------------
-- A bubble Java draws by itself (a remote cough, SneezeCoughPacket -> Say) binds Java's cache without the repair
-- seeing it (TESTING.md case 16).
init()
before = #drawn
local kim1 = mkPlayer("kim"); players.kim = kim1
javaShow("kim", "Cough!")
local kim2 = mkPlayer("kim"); players.kim = kim2   -- timeout + rebuild before kim speaks
printedBefore = #printed
fire(msg("kim", "after cough"), 0)
eq("cough first, then stale: redraw", #drawn, before + 1)
eq("cough first: redraw on live object", drawn[#drawn].obj == kim2, true)
eq("cough first: logged as stale", printed[printedBefore + 1],
   "[ChatBubbleFix] redrawing say bubble from kim: cached player is stale")
eq("cough first: copy marks another object", ChatBubbleFix.StaleFix.getBound("kim"), ChatBubbleFix.StaleFix.OTHER)
fire(msg("kim", "again"), 0);              eq("cough first: next message redrawn too", #drawn, before + 2)
fire(msg("kim", "again"), 0);              eq("same text again: copy decides, redraw", #drawn, before + 3)
local kim3 = mkPlayer("kim"); players.kim = kim3
kim1.dead = true                                    -- Java looks a dead entry up again
fire(msg("kim", "respawned"), 0);          eq("Java rebinds the live player: no redraw", #drawn, before + 3)
eq("copy follows Java to the live player", ChatBubbleFix.StaleFix.getBound("kim") == kim3, true)

-- A cough, then the player speaks before any timeout: Java drew on the live player.
init()
before = #drawn
local lou = mkPlayer("lou"); players.lou = lou
javaShow("lou", "Cough!")
fire(msg("lou", "hi"), 0);                 eq("cough then speech, same object: no redraw", #drawn, before)
eq("cough then speech binds live", ChatBubbleFix.StaleFix.getBound("lou") == lou, true)

-- Out of range: Java's draw doesn't set the say line, but the copy says Java holds the live player.
local mo = mkPlayer("mo"); players.mo = mo
fire(msg("mo", "near"), 0)
mo.inRange = false
printedBefore = #printed
fire(msg("mo", "far"), 0);                 eq("out of range, good binding: no redraw", #drawn, before)
eq("out of range: nothing logged", modLines(printedBefore), 0)
mo.inRange = true

-- The same text twice in a row: the say line can't show a new draw, so the copy decides.
local ned1 = mkPlayer("ned"); players.ned = ned1
fire(msg("ned", "same"), 0)
fire(msg("ned", "same"), 0);               eq("same text, good binding: no redraw", #drawn, before)
local ned2 = mkPlayer("ned"); players.ned = ned2
fire(msg("ned", "same"), 0);               eq("same text, stale: redraw", #drawn, before + 1)
fire(msg("ned", "same"), 0);               eq("same text, still stale: copy redraws", #drawn, before + 2)

-- Two messages in one tick to a stale object: each is checked against the line before the next one.
before = #drawn
local pam1 = mkPlayer("pam"); players.pam = pam1
fire(msg("pam", "bind"), 0)
local pam2 = mkPlayer("pam"); players.pam = pam2
addMsg(msg("pam", "one"), 0)
addMsg(msg("pam", "two"), 0)
handlers.OnTick()
eq("same tick, stale: both redrawn", #drawn, before + 2)
eq("same tick, stale: in order", drawn[#drawn - 1].line == "one" and drawn[#drawn].line == "two", true)

-- The speaker's object replaced between the message and the tick: the noted line is for another object, so the
-- copy decides.
before = #drawn
local quin1 = mkPlayer("quin"); players.quin = quin1
fire(msg("quin", "bind"), 0)
addMsg(msg("quin", "just before"), 0)
local quin2 = mkPlayer("quin"); players.quin = quin2
handlers.OnTick()
eq("replaced within the tick: redraw on the new object", #drawn == before + 1 and drawn[#drawn].obj == quin2, true)

-- Bubbles drawn with Say() (RPChat and other Lua mods) ------------------------------
-- p:Say(...) in the game's Lua looks Say up in IsoPlayer's method table.
local function say(p, ...) playerIndex.Say(p, ...) end
eq("Say wrapped", playerIndex.Say ~= gameSay, true)
eq("install again keeps one wrapper", ChatBubbleFix.SayHook.install() and playerIndex.Say == ChatBubbleFix.SayHook.wrapper, true)

init()
before = #drawn
local gus1 = mkPlayer("gus"); players.gus = gus1
sayCalls = {}
say(gus1, "hi")
eq("original Say called once", #sayCalls, 1)
eq("original Say gets the object", sayCalls[1].obj == gus1, true)
eq("original Say gets the args", sayCalls[1].n == 1 and sayCalls[1].args[1] == "hi", true)
handlers.OnTick()
eq("first Say binds, no redraw", #drawn, before)
eq("first Say binds live", ChatBubbleFix.StaleFix.getBound("gus") == gus1, true)
say(gus1, "again"); handlers.OnTick();       eq("same object, no redraw", #drawn, before)
local gus2 = mkPlayer("gus"); players.gus = gus2   -- timeout + rebuild
printedBefore = #printed
say(gus2, "*red*back"); handlers.OnTick()
eq("stale -> Say redraw", #drawn, before + 1)
eq("Say redraw logged", printed[printedBefore + 1],
   "[ChatBubbleFix] redrawing say bubble from gus: cached player is stale")
eq("Say redraw on live object", drawn[#drawn].obj == gus2, true)
eq("Say redraw uses the line Java drew", drawn[#drawn].line, "filtered:[col=255,0,0]back")
eq("Say redraw default range", drawn[#drawn].args[5], 30)
-- The say chat's range comes from the last say message, even a cancelled one.
local m25 = msg("me", "x", "say", 25); m25.cancel(); fire(m25, 0)
say(gus2, "range"); handlers.OnTick()
eq("Say redraw uses say chat range", drawn[#drawn].args[5], 25)
before = #drawn
-- Long form: only the "default" tag goes through the say chat.
sayCalls = {}
say(gus2, "w", 1, 1, 1, "Medium", 10, "whisper"); handlers.OnTick()
eq("long form, other tag ignored", #drawn, before)
eq("long form passes all args", sayCalls[1].n == 7 and sayCalls[1].args[7] == "whisper", true)
say(gus2, "d", 1, 1, 1, "Medium", 30, "default"); handlers.OnTick()
eq("long form, default tag repaired", #drawn, before + 1)
before = #drawn
say(localPlayer, "mine"); handlers.OnTick();  eq("local Say ignored", #drawn, before)
gus2.allowConversation = false
say(gus2, "muted"); handlers.OnTick();        eq("conversation off: ignored", #drawn, before)
gus2.allowConversation = true
gus2.zombie = true
say(gus2, "braains"); handlers.OnTick();      eq("zombie Say(line): ignored", #drawn, before)
gus2.zombie = false
ChatBubbleFix.enabled = false
say(gus2, "off"); handlers.OnTick();          eq("disabled flag, Say", #drawn, before)
ChatBubbleFix.enabled = true
-- Not allowed to talk: Java returns before the cache, so the first Say doesn't bind.
init()
local hal = mkPlayer("hal"); players.hal = hal; hal.allowConversation = false
say(hal, "silent"); handlers.OnTick()
eq("conversation off doesn't bind", ChatBubbleFix.StaleFix.getBound("hal"), nil)

-- The live player's old bubble expires between Java's draw and the check (updateChatLines clears the say line, build
-- 27379912). Java's draw always sets text, so a line gone to nil isn't a draw on the live player.
local function sayAsOldExpires(p, text)
    say(p, text)
    p.sayLine = nil
    handlers.OnTick()
end
init()
local kai1 = mkPlayer("kai"); players.kai = kai1
say(kai1, "one"); handlers.OnTick()
local kai2 = mkPlayer("kai"); players.kai = kai2
say(kai2, "two"); handlers.OnTick()           -- redrawn, so the live player shows a bubble
before = #drawn
sayAsOldExpires(kai2, "three")
eq("old bubble expires: redraw", #drawn == before + 1 and drawn[#drawn].obj == kai2, true)
eq("old bubble expires: live not taken for Java's object", ChatBubbleFix.StaleFix.getBound("kai") == kai1, true)
say(kai2, "four"); handlers.OnTick()
eq("bubble after the expiry: redraw", #drawn, before + 2)
sayAsOldExpires(kai2, "four")
eq("same text as the expired bubble: redraw", #drawn, before + 3)
-- Vanilla say messages take the same path.
before = #drawn
handlers.OnAddMessage(msg("kai", "five"), 0); javaShow("kai", "five")
kai2.sayLine = nil; handlers.OnTick()
eq("old bubble expires, vanilla message: redraw", #drawn, before + 1)

-- The copy has no entry: Java bound an object by itself (a cough), which was then replaced.
init()
players.lou = mkPlayer("lou"); javaShow("lou", "Cough!")
local lou2 = mkPlayer("lou"); players.lou = lou2
lou2.sayLine = "hi"
before = #drawn
sayAsOldExpires(lou2, "hi")
eq("old bubble expires, unknown binding: redraw", #drawn, before + 1)
eq("old bubble expires, unknown binding: another object",
   ChatBubbleFix.StaleFix.getBound("lou") == ChatBubbleFix.StaleFix.OTHER, true)

-- Java holds the live player, who is out of range when the old bubble expires: nothing to repair.
init()
local max = mkPlayer("max"); players.max = max
say(max, "near"); handlers.OnTick()
max.inRange = false
before = #drawn
sayAsOldExpires(max, "far")
eq("old bubble expires, out of range: no redraw", #drawn, before)
eq("old bubble expires, out of range: still live", ChatBubbleFix.StaleFix.getBound("max") == max, true)

-- RPChat: cancels the vanilla say bubble, then draws its own with Say() on the live object.
init()
before = #drawn
local ida1 = mkPlayer("ida"); players.ida = ida1
local function rpSay(p, text)
    local mv = msg(p:getUsername(), text, "say")
    handlers.OnAddMessage(mv, 0)   -- this mod's handler runs first
    mv.cancel()                    -- RPChat's handler
    say(p, text)                   -- RPChat's bubble
    handlers.OnTick()
end
rpSay(ida1, "one");                           eq("RPChat first bubble binds, no redraw", #drawn, before)
eq("RPChat binding from Say", ChatBubbleFix.StaleFix.getBound("ida") == ida1, true)
local ida2 = mkPlayer("ida"); players.ida = ida2
rpSay(ida2, "two");                           eq("RPChat stale: one redraw", #drawn, before + 1)
eq("RPChat redraw on live object", drawn[#drawn].obj == ida2, true)

-- Errors in the hook never break Say.
before = #drawn
local broken = mkPlayer("jo"); players.jo = broken
broken.isAllowConversation = nil              -- speaker() errors
sayCalls = {}; printedBefore = #printed
say(broken, "still said"); handlers.OnTick()
eq("hook error: original still called", #sayCalls, 1)
eq("hook error: no redraw", #drawn, before)
eq("hook error logged", printed[printedBefore + 1] ~= nil
   and printed[printedBefore + 1]:find("Say hook error", 1, true) ~= nil, true)
say(broken, "again"); handlers.OnTick()
local hookErrors = 0
for i = printedBefore + 1, #printed do
    if printed[i]:find("Say hook error", 1, true) then hookErrors = hookErrors + 1 end
end
eq("hook error logged once", hookErrors, 1)

-- Say missing from the method table: no wrap, no error.
local savedMeta = __classmetatables
__classmetatables = { ["IsoPlayer.class"] = { __index = {} } }
eq("no Say: install returns false", ChatBubbleFix.SayHook.install(), false)
__classmetatables = nil
eq("no metatables: install returns false", ChatBubbleFix.SayHook.install(), false)
__classmetatables = savedMeta

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
