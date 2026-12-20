# Chat Bubble Fix

## Scope
- Fixes vanilla say/shout bubbles going to a stale remote `IsoPlayer` in multiplayer (see `StaleFix.lua` header for the cause).
- Stays small and client-only, and works alongside any chat mod without that mod having to know about it: a mod
  that cancels vanilla's bubble (`setOverHeadSpeech(false)`) and draws its own needs no flag, because the repair
  runs a tick after `OnAddMessage` and skips cancelled bubbles. RP features don't go in here. No Fungusfriend mod
  requires this one (fungal-rp-chat dropped the dependency; its `BubbleText.lua` is a copy of `Text.lua`).
- Redrawn bubbles must look like vanilla's. `Text.lua` is a port of `ChatUtility.parseStringForChatBubble` and
  `Bubbles.FORMATS` copies `SayChat`/`ShoutChat.getDefaultSettings`. After a game update, diff those Java classes in the
  bytecode dump and update the port, and fungal-rp-chat's copy (`BubbleText.lua`, `Bubbles.FORMATS`) with it.
- After a game update, also check whether vanilla still loses the bubbles (`StaleFix.lua` header), and that
  `RangeBasedChat.showMessage` still skips a message whose `isOverHeadSpeech()` is false, and that
  `ChatElement.addChatLine` still sets the say line of the object it draws on (the repair checks it). If vanilla fixed
  the bug, the fix is retired, not kept. Also re-check the `Say()` path `SayHook.lua` mirrors: `IsoGameCharacter.Say` and
  `ProcessSay` (zombie and `allowConversation` checks, which tags reach `ChatManager.showInfoMessage`), and that
  info messages still skip `OnAddMessage` (`ChatBase.showMessage`).
- License: GPL-3.0-or-later, except `Text.lua` (ported game code, The Indie Stone's; see README License). New code
  ported from the game goes in `Text.lua` or another file headed the same way, never in a GPL file.

## Testing
- `tests/run-tests.ps1` runs the offline tests (LuaJIT with stubs for the game API).
- In-game checks are in `TESTING.md`. They need two clients; see the two-client section there.
