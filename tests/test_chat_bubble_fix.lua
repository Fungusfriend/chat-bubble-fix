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
local printed = {}
local realPrint = print
print = function(s) printed[#printed + 1] = s; realPrint(s) end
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
    p.addLineChatElement = function(self, line, ...)
        drawn[#drawn + 1] = { obj = self, line = line, args = { ... } }
    end
    return p
end

-- Load ---------------------------------------------------------------------
require "ChatBubbleFix/Core"
require "ChatBubbleFix/Text"
require "ChatBubbleFix/Bubbles"
require "ChatBubbleFix/StaleFix"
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
eq("icon", T.parseForBubble("an *axe* here"), "an [img=Item_Axe] here")
eq("icon with Item_ prefix in script", T.parseForBubble("*hammer*"), "[img=Item_Hammer]")
eq("icon closes color", T.parseForBubble("*red*a*axe*b"), "[col=255,0,0]a[/][img=Item_Axe]b")
eq("missing texture is text", T.parseForBubble("*notex*"), "*notex*")
eq("music", T.parseForBubble("*MUSIC*"), "[img=music]")
eq("emote asterisks kept", T.parseForBubble("*waves* hi"), "*waves* hi")
eq("unclosed", T.parseForBubble("hi *there"), "hi *there")
eq("lone star at end", T.parseForBubble("hi*"), "hi*")
eq("open color closed only at unclosed end", T.parseForBubble("*red*a*b"), "[col=255,0,0]a*b[/]")
eq("open color not closed when balanced", T.parseForBubble("*red*a"), "[col=255,0,0]a")
local many = string.rep("*axe*", 11)
eq("image cap 10", T.parseForBubble(many), string.rep("[img=Item_Axe]", 10) .. "*axe*")
eq("font ascii", T.selectFont("hello"), "Dialogue")

-- Stale binding mirror -----------------------------------------------------------
localPlayer = mkPlayer("me")
players.me = localPlayer
local bob1 = mkPlayer("bob")
players.bob = bob1
-- A message as Java sends it. m.cancel() is what another chat mod's handler does: setOverHeadSpeech(false).
local function msg(author, text, kind)
    local overHead = true
    return {
        isOverHeadSpeech = function() return overHead end,
        cancel = function() overHead = false end,
        getChat = function() return { getType = function() return kind or "say" end,
                                      getRange = function() return kind == "shout" and 60 or 30 end } end,
        getAuthor = function() return author end,
        getText = function() return text end,
    }
end
-- Java fires OnAddMessage, draws; the repair runs on the next tick.
local function fire(m, tab)
    handlers.OnAddMessage(m, tab)
    handlers.OnTick()
end
handlers.OnChatWindowInit()

fire(msg("bob", "first"), 0);              eq("first msg binds, no redraw", #drawn, 0)
fire(msg("bob", "second"), 0);             eq("same object, no redraw", #drawn, 0)
local bob2 = mkPlayer("bob"); players.bob = bob2   -- timeout + rebuild
local printedBefore = #printed
fire(msg("bob", "*red*after"), 0);         eq("stale -> redraw", #drawn, 1)
eq("redraw logged without debug mode", printed[printedBefore + 1],
   "[ChatBubbleFix] redrawing say bubble from bob: cached player is stale")
eq("redraw on live object", drawn[1] and drawn[1].obj == bob2, true)
eq("redraw parsed", drawn[1] and drawn[1].line, "[col=255,0,0]after")
eq("say range", drawn[1] and drawn[1].args[5], 30)
fire(msg("bob", "shout!", "shout"), 0);    eq("still stale, shout redraw", #drawn, 2)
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
handlers.OnChatWindowInit()
fire(msg("carl", "x"), 0);                 eq("reset rebinds", #drawn, 3)
ChatBubbleFix.enabled = false
players.carl = mkPlayer("carl")
fire(msg("carl", "y"), 0);                 eq("disabled flag", #drawn, 3)
ChatBubbleFix.enabled = true

-- Another chat mod cancels the bubble -------------------------------------------
handlers.OnChatWindowInit()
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
handlers.OnChatWindowInit()
before = #drawn
local eve1 = mkPlayer("eve"); players.eve = eve1
m = msg("eve", "cancelled first"); handlers.OnAddMessage(m, 0); m.cancel(); handlers.OnTick()
eq("cancelled first msg doesn't bind", ChatBubbleFix.StaleFix.getBound("eve"), nil)
players.eve = mkPlayer("eve")
fire(msg("eve", "first real"), 0);         eq("first real msg binds, no redraw", #drawn, before)
-- Messages queued before Init are dropped.
handlers.OnChatWindowInit()
players.eve = mkPlayer("eve")
handlers.OnAddMessage(msg("eve", "queued"), 0)
handlers.OnChatWindowInit()
handlers.OnTick()
eq("queued before Init dropped", ChatBubbleFix.StaleFix.getBound("eve"), nil)
-- Two messages in one tick: the first binds, the second sees the binding.
local fay = mkPlayer("fay"); players.fay = fay
handlers.OnAddMessage(msg("fay", "a"), 0)
handlers.OnAddMessage(msg("fay", "b"), 0)
handlers.OnTick()
eq("same tick, no redraw", #drawn, before)
eq("same tick binds", ChatBubbleFix.StaleFix.getBound("fay") == fay, true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
