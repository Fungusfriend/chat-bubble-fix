# Testing Chat Bubble Fix

The bug only shows with two players, so in-game testing needs two clients on one server. One person can run both on one
PC (below).

## Offline tests

```powershell
.\tests\run-tests.ps1
```

They cover the text port (colour and icon markup, vanilla's quirks), the stale-binding logic and the `Say()` wrapper,
with the game API stubbed out. They don't prove the game calls behave as expected: that's what the in-game cases are for.

## Two clients on one PC

Follow [`MP-TWO-CLIENTS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/docs/MP-TWO-CLIENTS.md) in
[pz-tools](https://github.com/Fungusfriend/pz-tools) (shortcuts, server setup). For this mod:

- Deploy with pz-tools' [`Deploy-PzMods.ps1`](https://github.com/Fungusfriend/pz-tools/blob/main/scripts/Deploy-PzMods.ps1):
  `Deploy-PzMods.ps1 chat-bubble-fix -NoSteam`, then restart whatever was running.
- Server `servertest.ini`: `Mods=ChatBubbleFix` (empty for case 1). Case 12 also needs
  `Deploy-PzMods.ps1 fungal-rp-chat -NoSteam` and `Mods=ChatBubbleFix;FungalRPChat`. Cases 13 and 14 need RPChat
  (Workshop 3665391951, mod id `RPChat`) in the non-Steam profiles: pz-tools'
  `Link-PzWorkshopMods.ps1 3665391951`, then `Mods=RPChat` (13) or `Mods=ChatBubbleFix;RPChat` (14).
- **B (`tester2`) is the viewer, A (`admin`) is the speaker.** Put both characters next to each other.

### Why the viewer must be the non-admin

The server sends a player's movement updates to a client only while the player is in that client's loaded area and
visible to it, except for staff: a client whose role ranks above the sender's (or is admin) gets the sender's reliable
updates, every 2 s, from anywhere on the map (`PlayerPacket.processServer`, build 42). So remote players never time
out on an admin's client, and the bug never shows there. On an ordinary player's client, any staff member or player
who goes out of range or invisible for over 5 s is replaced by a new object, and their bubbles stop.

## In-game cases

Watch B's `C:\Development\PZ-Dev-NoSteam-B\console.txt`. Every repair logs a line, debug mode or not:
`[ChatBubbleFix] redrawing say bubble from admin: cached player is stale`.

**Time A out on B's client** (A must have spoken near B first, so B's cache holds A's current object), then bring A back:
- **Invisible** (easiest): A types `/invisible` in chat, waits 10 s, types `/invisible` again. From the server console:
  `invisibleplayer "admin" -true`, then `-false`.
- **Teleport**: server console `teleportto "admin" 10000,10000,0`, wait 10 s, then `teleport "admin" "tester2"`.
- **Lag**: freeze the viewer, client B, for 7 s with pz-tools' `.\scripts\Suspend-PzClient.ps1 B`. When B resumes, A
  flickers: B timed A out and built a new object. Freezing A doesn't work: the server keeps sending a silent player's
  last state to players near them, so B never times A out. Under about 6 s nothing times out; over about 10 s the
  server drops B's connection (see `MP-TWO-CLIENTS.md`). If B gets disconnected, try `-Seconds 6`.

| # | Case | Last run |
|---|---|---|
| 1 | **Repro without the fix.** `Mods=` empty, server restarted. A says something: B sees the bubble. Time A out, bring A back, A says something: B sees it in chat but **no bubble**. Reconnect B to reset. Repeat with each trigger (invisible, teleport, lag), and note which ones reproduce it. | 2026-12-09 |
| 2 | **Fix.** `Mods=ChatBubbleFix`, server restarted, both clients rejoined. Same steps as 1: after A comes back, B sees A's bubble, and B's console shows the redraw line. | |
| 3 | **No double bubble.** Without a timeout, A speaks several times. B sees one bubble per message and no redraw line. | |
| 4 | **Shout.** After a timeout, A shouts (`/shout` or `/s`). B sees the bubble from further away (60 tiles instead of 30). | |
| 5 | **Markup matches vanilla.** Before a timeout, A says `*red*hot *axe* *waves*`. Note how B's bubble looks. After a timeout, A says it again. The redrawn bubble looks the same (red text, axe icon, `*waves*` as text). | |
| 6 | **Range.** After a timeout, A walks 40 tiles from B and says something. B gets neither the chat line nor a bubble (the server only sends say within 30 tiles). | |
| 7 | **Viewer reconnect resets.** After case 2, B disconnects and rejoins. A speaks: one bubble, no redraw line. | |
| 8 | **Speaker relogs.** A disconnects and rejoins, then speaks. B sees one bubble. Expected with a redraw line (B's client built a new player for A, the same as a timeout); a bubble without one means vanilla handled this path, also a pass, but note it. | |
| 9 | **Speaker dies and respawns.** A speaks after respawning: B sees one bubble, no redraw line (vanilla re-resolves a dead cached player). | |
| 10 | **No errors.** Search both clients' `console.txt` for `ChatBubbleFix`, `ERROR` and `tried to call nil`. There must be no `IsoPlayer.Say not found` or `Say hook error` line: either means bubbles drawn with `Say()` aren't repaired. | |
| 11 | **First message before the player exists.** If A's first message after B joins arrives while B's client has no player for A, vanilla caches null and never looks again, so A never gets bubbles on B. Setup: A turns invisible next to B, then B disconnects and rejoins, so B's cache is empty and A isn't sent to B. A says something, turns visible, waits until B can see A, then says something else. **Without the fix** (`Mods=` empty, run with case 1): B sees both chat lines but no bubble for the second. **With the fix** (run with case 2): B sees the second bubble, and the redraw line ends `cached player is null`. If B doesn't get the first chat line at all, the server didn't send it to B: note that, and try A speaking within a second of B joining instead. | |
| 12 | **Chat mod that cancels vanilla's bubble.** `Mods=ChatBubbleFix;FungalRPChat` (Fungal RP Chat cancels every vanilla say/shout bubble and draws its own). Time A out, bring A back. A presses the Shout key, then says `/s hi`. B sees one bubble per message, in A's name colour, and B's console has no redraw line. | |
| 13 | **Repro: RPChat without the fix.** `Mods=RPChat`, server restarted. A says `/s hi`: B sees RPChat's bubble. Time A out, bring A back, A says `/s hi again`: B sees it in chat but **no bubble**. Also try `/me waves` and typing without sending (RPChat's typing dots, sandbox `EnableTextBubbles`). If B still sees the bubbles, RPChat isn't affected, and case 14 only checks for double bubbles. | |
| 14 | **Fix: RPChat.** `Mods=ChatBubbleFix;RPChat`, server restarted, both clients rejoined. Before a timeout, A says `/s hi`: B sees one bubble and no redraw line. Time A out, bring A back, then repeat case 13's messages: B sees one bubble for each, and B's console shows `redrawing say bubble from admin: cached player is stale` for each. RPChat's typing dots (sandbox `EnableTextBubbles`) log a redraw line every few seconds while A types: expected. | |

## Results

| Build | Date | Pass / fail | Notes |
|---|---|---|---|
| 42.22.2 (Steam build 26486631) | 2026-12-07 | 1: pass | Bug reproduced on B (`Mods=` empty). |
| 42.22.2 (Steam build 26486631) | 2026-12-07 | 2: pass | Invisible 5+ s and teleport away 5+ s: B logged the redraw line and showed the bubble both times. Lag trigger not run. |
| 42.22.2 (Steam build 26486631) | 2026-12-09 | 1: pass | Invisible and teleport reproduced again. Lag: freezing B 7 s reproduced it (A flickered on B; A's message in chat, no bubble). Freezing A 7 s didn't: A stayed on B and the bubble showed. |
| | | | |

## Known limits

- Bubbles from container icons (`*name*` for a `media/ui/Container_*` texture) stay as text when redrawn. Item icons
  work.
- Font choice for non-English text is approximate (vanilla checks the loaded Dialogue font's size).
- Messages sent with chat output turned off for their tab don't fire `OnAddMessage`, so they can't be repaired.
- Bubbles Java draws with `Say()` itself, such as another player's sneeze or cough, never pass through Lua, so they
  can't be repaired. If one is a player's first bubble since you connected, later bubbles from that player may also go
  unrepaired until their object is replaced again (never doubled).
