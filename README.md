# Chat Bubble Fix

Project Zomboid (Build 42) client mod. Fixes other players' chat bubbles disappearing in multiplayer after they teleport,
go invisible, or leave your area and come back, or after your own game freezes or lags for a few seconds.

## The bug

`zombie.chat.defaultChats.RangeBasedChat` (say and shout) keeps a static `username -> IsoPlayer` cache for drawing
bubbles. It refreshes an entry only when the cached player is dead, and clears the cache only when your own chat is set
up (connecting).

When your client gets no update about a remote player for 5 s (`GameClient.REMOTE_PLAYER_TIMEOUT`), it removes their
`IsoPlayer` (`receivePlayerTimeout`) and builds a new one when they're back (`ConnectedPacket`). That happens when they
teleport, go invisible, or leave your area, or when your own client freezes or lags for over 5 s. Their lag doesn't
cause it: the server keeps sending a silent player's last state to the players near them. The cache still points
to the removed object, so every later bubble goes to a chat element that's never drawn. Messages still show in the chat
window. Reconnecting clears the cache, which is why relogging "fixes" it.

Second, smaller bug in the same code: if someone's first message arrives before your client has their player, `null` is
cached and they never get bubbles until you reconnect.

Both are reported to The Indie Stone in one
[bug report](https://theindiestone.com/forums/topic/104055-42222-mp-another-players-chat-bubbles-stop-showing/), with a
suggested fix.

## The fix

Lua can't touch the cache, so `StaleFix.lua` checks where each bubble went. `OnAddMessage` fires just before the Java
code draws the bubble; the fix notes the speaker's say line on the player object the client has now, queues the
message, and checks it on the next tick, once every other `OnAddMessage` handler has run. Java's draw
(`ChatElement.addChatLine`) sets the say line of the object it draws on, so if the live player's line didn't change,
the bubble went to another object, and the fix draws it on the live player with vanilla's markup and settings. When
the line changed, Java drew on the right player, and the fix does nothing. A line that's gone isn't a draw: the
player's previous bubble expired in between, so it counts as unchanged.

Two cases need a copy of the cache, which the fix keeps by the same rules as Java, corrected by what the check sees:
when the new text equals the live player's say line already, and when the line didn't change because you're out of
the bubble's range (Java's draw sets nothing then). If the copy says Java holds the live player, an unchanged line
means out of range, and nothing is redrawn.

Chat mods that cancel vanilla's bubble in their own `OnAddMessage` handler (`message:setOverHeadSpeech(false)`) and
draw their own need nothing: Java neither draws nor caches a cancelled bubble, and the fix skips it, whichever
handler runs first.

Bubbles drawn with `player:Say(text)` hit the same bug: Java sends them through the say chat and its cache, but they
aren't shown in chat, so `OnAddMessage` never fires. Chat mods such as RPChat draw every bubble this way. `SayHook.lua`
wraps `IsoPlayer:Say` for Lua callers: it notes the live player's say line, calls the original unchanged, then
queues the bubble for the same check. Java calling `Say` itself (another player's sneeze or cough) doesn't pass through
Lua, so those bubbles aren't repaired, but the bubbles after them are checked as usual.

## For other mods

```lua
require "ChatBubbleFix/Bubbles"

-- Draw a bubble on whatever object the client has for this player now.
ChatBubbleFix.Bubbles.show("username", "*red*Hello", { format = "say" })
ChatBubbleFix.Bubbles.show(player, "Raw [col=255,0,0]markup", { raw = true, range = 15, r = 1, g = 0.8, b = 0.2 })

-- Vanilla bubble markup, as a string.
ChatBubbleFix.Text.parseForBubble("*red*hot *axe*")   --> "[col=255,0,0]hot [img=Axe]"

-- Turn off the vanilla repair. Not needed to stop double bubbles if your mod cancels vanilla's bubble with
-- message:setOverHeadSpeech(false): the repair skips those.
ChatBubbleFix.enabled = false
```

Don't keep `IsoPlayer` references for remote players across frames: they go stale for the same reason. Look players up
by username when you need them (`Bubbles.getLivePlayer`).

Bubbles your mod draws with `player:Say(text)` are repaired without any change to your mod. If your mod also wraps
`IsoPlayer:Say`, call the original: the wrappers chain in either load order.

## Layout

| File | What it does |
|---|---|
| `Core.lua` | Namespace, `enabled` flag, logging (`info` always; `log` only with `-debug`). `logRedraws()`: whether to log each repaired bubble (the player's "Log repaired bubbles" option, default off, or `-debug`). |
| `Text.lua` | Port of `ChatUtility.parseStringForChatBubble` and `RangeBasedChat.selectFont`. |
| `Bubbles.lua` | Vanilla say/shout bubble settings, live player lookup, `show()`. |
| `StaleFix.lua` | The repair, a tick after `OnAddMessage` or `Say()`: checks the live player's say line, with a copy of the Java cache for when the line can't tell. |
| `SayHook.lua` | Wraps `IsoPlayer:Say` so bubbles drawn with `Say()` are repaired too. |
| `Options.lua` | The Chat Bubble Fix page in Options > Mods, with the "Log repaired bubbles" tick box. Each player sets it for their own game; its English text is in `media/lua/shared/Translate/EN/UI.json`. |

## Versions

The Workshop item changes only when a version is released. Each release is tagged `vX.Y.Z` and listed under
[Releases](https://github.com/Fungusfriend/chat-bubble-fix/releases), with its notes in [CHANGELOG.md](CHANGELOG.md).
`main` can have changes that aren't released yet.

## Testing

See [TESTING.md](TESTING.md). Offline tests: `.\tests\run-tests.ps1` (needs LuaJIT). `tests\ingame\ChatBubbleFixTest`
is a server-side test helper for the in-game cases: it isn't part of the mod and never ships.

## Contributing

Bug reports, fixes, and translations are welcome: see the shared
[contributing guide](https://github.com/Fungusfriend/.github/blob/main/CONTRIBUTING.md).

## License

Copyright (C) 2026 Fungusfriend. Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later):
see [LICENSE](LICENSE). A copy ships with the mod in `Contents/mods/ChatBubbleFix/LICENSE`.

### Exception: code ported from the game

`Text.lua` ports Java code from Project Zomboid (`zombie.chat.ChatUtility.parseStringForChatBubble` and
`RangeBasedChat.selectFont`), which belongs to The Indie Stone. That file is not licensed under the GPL; its header
says so.

Additional permission under GNU GPL version 3 section 7: If you modify this mod, or any covered work, by combining it
with `Text.lua` (or a modified version of it), containing parts covered by the terms of Project Zomboid's licence, the
licensors of this mod grant you additional permission to convey the resulting work.

### Exception: the mod icon

`Contents/mods/ChatBubbleFix/common/chatbubblefix_icon.png` is made by
[Vectors Market](https://www.flaticon.com/authors/vectors-market) from [Flaticon](https://www.flaticon.com/), resized
to 32×32. It's used under Flaticon's license, with the credit on the Workshop page, and is not licensed under the
GPL.
