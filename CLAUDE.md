# Chat Bubble Fix

## Scope
- Fixes vanilla say/shout bubbles going to a stale remote `IsoPlayer` in multiplayer (see `StaleFix.lua` header for the cause).
- Stays small and client-only. A future roleplay chat mod is a separate repo that requires `ChatBubbleFix` and uses
  `ChatBubbleFix.Bubbles` / `ChatBubbleFix.Text`; RP features don't go in here.
- Redrawn bubbles must look like vanilla's. `Text.lua` is a port of `ChatUtility.parseStringForChatBubble` and
  `Bubbles.FORMATS` copies `SayChat`/`ShoutChat.getDefaultSettings`. After a game update, diff those Java classes in the
  bytecode dump and update the port.
- License: GPL-3.0-or-later, except `Text.lua` (ported game code, The Indie Stone's; see README License). New code
  ported from the game goes in `Text.lua` or another file headed the same way, never in a GPL file.

## Testing
- `tests/run-tests.ps1` runs the offline tests (LuaJIT with stubs for the game API).
- In-game checks are in `TESTING.md`. They need two clients; see the two-client section there.
