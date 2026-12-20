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
  TICS (Workshop 3366438318, mod id `TICS`, folder `TotalImmersiveChatSystem`) in the non-Steam profiles: pz-tools'
  `Link-PzWorkshopMods.ps1 3366438318`, then `Mods=ChatBubbleFix;TICS` (`Mods=TICS` without the fix). Cases 13 and
  14 need RPChat (Workshop 3665391951, mod id `RPChat`, folder `SC_RPC42`) the same way:
  `Link-PzWorkshopMods.ps1 3665391951`, then `Mods=RPChat` (13) or `Mods=ChatBubbleFix;RPChat` (14). The link script
  adds the mod id to `Mods=` while the server is stopped; `-Remove` takes the links out again.
- Case 16 also needs the test helper `ChatBubbleFixTest` (`tests\ingame\ChatBubbleFixTest`), which makes the server
  cough for a player on request. It's in `tests\`, so `Deploy-PzMods.ps1` doesn't deploy it and it never ships: copy it
  into the non-Steam server and every non-Steam client profile (a client can't join without the server's mods), with
  the server stopped, from the repo root:
  `foreach ($p in 'PZ-Dev-Server-NoSteam','PZ-Dev-NoSteam-A','PZ-Dev-NoSteam-B','PZ-Dev-NoSteam-C') { if (Test-Path "C:\Development\$p") { robocopy tests\ingame\ChatBubbleFixTest "C:\Development\$p\mods\ChatBubbleFixTest" /MIR /NJH /NJS /NP } }`.
  Then `Mods=ChatBubbleFix;ChatBubbleFixTest`. Afterward, take `ChatBubbleFixTest` out of `Mods=` and delete those
  `mods\ChatBubbleFixTest` folders.
- On B, once: join, then Options > Mods > Chat Bubble Fix, tick "Log repaired bubbles" and apply, so the cases can
  see each repair in B's console. The game saves it in B's profile (`C:\Development\PZ-Dev-NoSteam-B\Lua\ModOptions.ini`,
  line `tickbox|ChatBubbleFix|LogRedraws|true`), so it stays on for later runs and doesn't need the server.
- **B (`tester2`) is the viewer, A (`admin`) is the speaker.** Put both characters next to each other.

### Why the viewer must be the non-admin

The server sends a player's movement updates to a client only while the player is in that client's loaded area and
visible to it, except for staff: a client whose role ranks above the sender's (or is admin) gets the sender's reliable
updates, every 2 s, from anywhere on the map (`PlayerPacket.processServer`, build 42). So remote players never time
out on an admin's client, and the bug never shows there. On an ordinary player's client, any staff member or player
who goes out of range or invisible for over 5 s is replaced by a new object, and their bubbles stop.

## In-game cases

Watch B's `C:\Development\PZ-Dev-NoSteam-B\console.txt`. With B's "Log repaired bubbles" option ticked (see the
setup above), every repair logs a line: `[ChatBubbleFix] redrawing say bubble from admin: cached player is stale`.
Without it, only a client in debug mode logs them, and B can't join in debug mode as an ordinary player.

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
| 2 | **Fix.** `Mods=ChatBubbleFix`, server restarted, both clients rejoined. Same steps as 1: after A comes back, B sees A's bubble, and B's console shows the redraw line. | 2026-12-12 |
| 3 | **No double bubble.** B must not have timed A out since B joined: a timeout leaves vanilla's cache stale until B reconnects, so every later message from A is redrawn. After case 2, B disconnects and rejoins first. A speaks several times. B sees one bubble per message and no redraw line. | 2026-12-12 |
| 4 | **Shout.** After a timeout, A yells (`/yell` or `/y`; vanilla has no `/shout`), then presses the Shout key (`Q`, the "HEY!" callout). In multiplayer the callout is sent as a shout chat message too, so it's repaired the same way. B sees each bubble from further away (60 tiles instead of 30), and B's console logs `redrawing shout bubble` for each. Far away or through walls, part of the line is garbled: vanilla does that to every bubble (`ChatElement.addChatLine`), redrawn or not. | 2026-12-12 |
| 5 | **Markup matches vanilla.** B reconnects first (see case 3), so the first bubble is vanilla's. Before a timeout, A says `*red*hot *axe* *waves*`. Note how B's bubble looks. After a timeout, A says it again. The redrawn bubble looks the same (red text, axe icon, `*waves*` as text). | 2026-12-12 |
| 6 | **Range.** After a timeout, A walks 40 tiles from B and says something. B gets neither the chat line nor a bubble (the server only sends say within 30 tiles). | 2026-12-12 |
| 7 | **Viewer reconnect resets.** After case 2, B disconnects and rejoins. A speaks: one bubble, no redraw line. | 2026-12-12 |
| 8 | **Speaker relogs.** B reconnects first (see case 3), then A speaks once, so B's cache holds A's current player (one bubble, no redraw line). A disconnects and rejoins, then speaks. B sees one bubble. Expected with a redraw line (B's client built a new player for A, the same as a timeout); a bubble without one means vanilla handled this path, also a pass, but note it. | 2026-12-12 |
| 9 | **Speaker dies and respawns.** B reconnects first (see case 3), then A speaks once, so B's cache holds A's current player (one bubble, no redraw line). A dies and respawns, then speaks: B sees one bubble, no redraw line (vanilla re-resolves a dead cached player). | 2026-12-12 |
| 10 | **No errors.** Search both clients' `console.txt` for `ChatBubbleFix`, `ERROR` and `tried to call nil`. There must be no `IsoPlayer.Say not found` or `Say hook error` line: either means bubbles drawn with `Say()` aren't repaired. | 2026-12-12 |
| 11 | **First message before the player exists.** If A's first message after B joins arrives while B's client has no player for A, vanilla caches null and never looks again, so A never gets bubbles on B. Setup: A turns invisible next to B, then B disconnects and rejoins, so B's cache is empty and A isn't sent to B. A says something, turns visible, waits until B can see A, then says something else. **Without the fix** (`Mods=` empty, run with case 1): B sees both chat lines but no bubble for the second. **With the fix** (run with case 2): B sees the second bubble, and the redraw line ends `cached player is null`. If B doesn't get the first chat line at all, the server didn't send it to B: note that, and try A speaking within a second of B joining instead. | 2026-12-12 |
| 12 | **Chat mod that cancels vanilla's bubble.** `Mods=ChatBubbleFix;TICS` (Total Immersive Chat System, Workshop 3366438318, default sandbox options), server restarted, both clients rejoined. TICS cancels every vanilla player bubble (`setOverHeadSpeech(false)`) and draws its own, finding the speaker by username each time. Time A out, bring A back. A presses the Shout key (`Q`): vanilla sends the callout as a chat message, TICS cancels its bubble and shows its own yell bubble instead. Then A says `/s hi`: TICS sends that over its own network, not vanilla chat, so Chat Bubble Fix never sees it. B sees one TICS bubble per message, never a vanilla bubble as well, and B's console has no redraw line. **Without the fix** (`Mods=TICS`), B also sees every TICS bubble: TICS finds the player itself, so vanilla's stale cache doesn't affect it. | 2026-12-12 |
| 13 | **Repro: RPChat without the fix.** `Mods=RPChat`, server restarted. A says `/s hi`: B sees RPChat's bubble. Time A out, bring A back, A says `/s hi again`: B sees it in chat but **no bubble**. Also try `/me waves` and typing without sending (RPChat's typing dots, sandbox `EnableTextBubbles`). If B still sees the bubbles, RPChat isn't affected, and case 14 only checks for double bubbles. | 2026-12-12 |
| 14 | **Fix: RPChat.** `Mods=ChatBubbleFix;RPChat`, server restarted, both clients rejoined. Before a timeout, A says `/s hi`: B sees one bubble and no redraw line. Time A out, bring A back, then repeat case 13's messages: B sees one bubble for each, and B's console shows `redrawing say bubble from admin: cached player is stale` for each. RPChat's typing dots (sandbox `EnableTextBubbles`) log a redraw line every few seconds while A types: expected. | 2026-12-12 |
| 15 | **Redraw logging is per player, off by default.** `Mods=ChatBubbleFix`. Before starting B, remove the `tickbox\|ChatBubbleFix\|LogRedraws\|...` line from B's `Lua\ModOptions.ini` (or delete the file, which also resets other mods' options). B joins and opens Options > Mods: a Chat Bubble Fix page shows "Log repaired bubbles", unticked, with its tooltip. Time A out, bring A back, A says something: B sees the bubble, and B's console has no `[ChatBubbleFix] redrawing` line. Then, without leaving the game or restarting the server, B ticks the option and applies. Time A out again, A speaks: the bubble shows and B logs the redraw line, so the change takes effect at once. B quits and rejoins: the option is still ticked. Untick it again afterwards if other cases need it off; the setup above leaves it on. | 2026-12-19 |
| 16 | **First bubble is a cough.** Java draws a remote player's cough or sneeze bubble with `Say()` itself, so the mod never sees it (Known limits). If it's A's first bubble on B since B joined, vanilla's cache binds A's object then, and the mod's copy of the cache doesn't. Only the server can make A cough for B: in multiplayer, colds and coughs run on the server, and a cough triggered from A's own Lua console or debug menu never reaches B (and leaves A coughing nonstop). So this case uses the test helper (see setup). `Mods=ChatBubbleFix;ChatBubbleFixTest` only (a chat mod's typing dots or other `Say()` bubbles would come first), server restarted. A starts the game with `-debug`, for the Lua console. A's character has no cold and isn't a Smoker, so no natural cough comes first. Setup: B disconnects and rejoins, and A doesn't speak, emote, or shout. A runs `sendClientCommand("ChatBubbleFixTest", "cough", {})` in the Lua console: the server's console logs `[ChatBubbleFixTest] cough for admin: cough` (or `sneeze`), and B sees a `Cough!` or `Ah-choo!` bubble over A and hears it. A disconnects and rejoins, as in case 8, or times out on B (invisible 5+ s, then visible): either replaces A's object on B. Then A says something, waits 5 s, and says something else. **Pass:** B sees a bubble for both messages and logs a redraw line for each. **Known limit:** B sees both in chat but no bubble and no redraw line. Then time A out (invisible) and A speaks again: B should show the bubble with a redraw line, which shows that the next replacement of A's object ends the problem. If B shows no cough bubble: no helper line in the server's console means the helper didn't load (look for `loading ChatBubbleFixTest`); a helper line means the server sent it, so note that B didn't show it. | 2026-12-19 |

## Results

| Build | Date | Pass / fail | Notes |
|---|---|---|---|
| 42.22.2 (Steam build 26486631) | 2026-12-07 | 1: pass | Bug reproduced on B (`Mods=` empty). |
| 42.22.2 (Steam build 26486631) | 2026-12-07 | 2: pass | Invisible 5+ s and teleport away 5+ s: B logged the redraw line and showed the bubble both times. Lag trigger not run. |
| 42.22.2 (Steam build 26486631) | 2026-12-09 | 1: pass | Invisible and teleport reproduced again. Lag: freezing B 7 s reproduced it (A flickered on B; A's message in chat, no bubble). Freezing A 7 s didn't: A stayed on B and the bubble showed. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 2: pass | Invisible, teleport, and lag (B frozen 7 s): B showed A's bubble after each. B's console has one `redrawing say bubble from admin: cached player is stale` line per trigger, and no `Say hook error` or `IsoPlayer.Say not found` line. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 3: pass | First run, straight after case 2 without B reconnecting, was invalid: B redrew all 9 of A's messages (one bubble each, no doubles), as the cache was still stale. Re-run after B rejoined: 9 messages, no double bubbles, no redraw line in B's console. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 7: pass | Run as case 3's re-run: after case 2's timeouts, B disconnected and rejoined. Each of A's 9 messages showed one bubble on B, with no redraw line. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 4: pass | After an invisible timeout, A's `/yell` showed on B beyond say range, and so did A's `Q` callouts (`HEY!`, `HEY YOU!`, `OVER HERE!`). B logged `redrawing shout bubble from admin: cached player is stale` for each yell and callout. A long yell from far away was partly garbled on B, as vanilla garbles distant and other-room lines. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 5: fail | B's cache was still stale from case 4, so all three messages were redrawn and B never showed vanilla's bubble. The redrawn bubble had red `hot` and `*waves*` as text, but `Item_Axe` as text instead of the axe icon (A's own bubble showed the icon). Cause: `Text.lua` emitted `[img=Item_Axe]`, while vanilla emits `[img=Axe]` and `TextDrawObject` adds `Item_` when it loads the texture. Fixed on `fix/chat-icon-names`; re-run after deploying it. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 5: pass | Re-run with `fix/chat-icon-names` (c9d0974) deployed, B freshly joined. A's first message was vanilla's bubble on B (no redraw line). After a timeout, B redrew A's next two messages (one redraw line each), and they looked the same as vanilla's: red `hot`, the axe icon, and `*waves*` as text. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 6: pass | After case 5's timeout, A spoke from about 20, 30, and 20–30 tiles. B redrew the 20 and 20–30 tile messages (one redraw line each). The 30 tile message reached neither B's chat nor its log, so no bubble. Run at 30 tiles rather than 40. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 8: not conclusive | Bubble showed both times, but neither run tested the relog path. Run 1: A relogged while B's cache was still stale from case 5, so B's redraw line came from that. Run 2: B relogged, then A relogged before speaking, so B's cache was empty and vanilla cached the new player (no redraw line). Re-run with the steps now in case 8. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 8: pass | Re-run: B rejoined, A spoke once (bubble, no redraw line), A relogged and spoke again. B showed the bubble and logged `redrawing say bubble from admin: cached player is stale`: the relog leaves vanilla's cache stale, and the mod repairs it, as with a timeout. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 9: not conclusive | B didn't reconnect after case 8, so its cache still held A's player from before the relog. A's messages before death and after respawn were both redrawn (`cached player is stale`), and both bubbles showed, but that staleness came from case 8, so the death path wasn't tested. Re-run with the steps now in case 9. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 9: pass | Re-run: B rejoined, A spoke once (bubble, no redraw line), A died and respawned, then spoke. B showed one bubble and logged no redraw line: vanilla re-resolved the dead cached player. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 10: pass | Searched both clients' logs from today's two sessions (cases 2–9): no `tried to call nil`, `Say hook error` or `IsoPlayer.Say not found`. The only `ChatBubbleFix` lines are `loading ChatBubbleFix`, the redraw lines, and the harmless `AnimSets`/`actiongroups` traces. Every other `ERROR` is vanilla (`Player.isConsistent`, fonts, recipes, fluid containers, map data). |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 11: pass (with the fix) | A invisible next to B, B rejoined. A's first message reached B's chat with no bubble (A not present on B). A turned visible and spoke again: B showed the bubble and logged `redrawing say bubble from admin: cached player is null`. The run without the fix (`Mods=` empty, with case 1) hasn't been done. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 11: pass (without the fix) | `Mods=` empty, mod removed from all profiles. Same steps: B got both chat lines but no bubble for either; B's console has no `ChatBubbleFix` lines. The bug reproduces, and the fix (row above) repairs it. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 12: pass (without the fix) | `Mods=TICS`, ChatBubbleFix removed from all profiles. A relogged, which leaves vanilla's cache stale (case 8), then pressed `Q` three times (`HEY!`, `HEY!`, `OVER HERE!`) and spoke. B showed a TICS bubble for each of A's messages. No Lua or TICS errors in B's console. The run with the fix (`Mods=ChatBubbleFix;TICS`) hasn't been done. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 12: pass (with the fix) | `Mods=TICS;ChatBubbleFix` (main 85acbfe; load order doesn't matter, as the repair runs a tick after every `OnAddMessage` handler). Both clients loaded both mods. After a timeout, A's `Q` callout (`HEY YOU!`) and messages each showed one TICS bubble on B and no vanilla bubble. B's console has no `[ChatBubbleFix]` line, so the mod skipped the bubble TICS cancelled, and no Lua errors. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 13: pass | `Mods=RPChat` (Workshop 3665391951, folder `SC_RPC42`), ChatBubbleFix removed. A's first `/s hi` showed RPChat's bubble on B. B then timed A out (`Player.isConsistent` at about 22:46). After that, `/s hi again` and `/me waves` showed in B's chat but with no bubble, and RPChat's typing dots didn't show either. RPChat is affected: it draws its bubbles and dots with `Say()` on the player from `getOnlinePlayers()`, which goes through vanilla's stale say chat cache. Its say also goes out as a vanilla say message formatted as a radio line (`• [Male voice] h-szzt-i` in the server log), whose bubble RPChat cancels. No Lua errors. |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 14: pass | `Mods=RPChat;ChatBubbleFix` (main 85acbfe), server restarted, both clients rejoined. Before a timeout, A's `/s hi` showed one bubble on B with no redraw line. B then timed A out (`Player.isConsistent` at about 22:51:48). After that, B showed a bubble for each of A's messages and logged five `redrawing say bubble from admin: cached player is stale` lines within 9 s: one at the time of `/s hi again`, the rest fitting `/me waves` and RPChat's typing dots. No `Say hook error`, `IsoPlayer.Say not found`, or Lua errors. With case 13, this shows `SayHook.lua` repairs bubbles RPChat draws with `Say()`. |
| 42.22.2 (Steam build 26486631) | 2026-12-13 | 15: pass | `Mods=ChatBubbleFix` (`docs/release-prep` f7d0ffc, 0.2.0). Off: `LogRedraws = false` in `servertest_SandboxVars.lua`; A's Sandbox Options page showed "Log repaired bubbles" unticked, and B listed `LogRedraws false` on joining. After a timeout, B showed A's bubbles and logged no `[ChatBubbleFix]` line. On: ticked on A's Sandbox Options page, which saved `LogRedraws = true`, server restarted, both rejoined (B listed `LogRedraws true`). After a timeout, B showed A's bubble and logged `redrawing say bubble from admin: cached player is stale`. No Lua errors either run. B's console also has `mod "ChatBubbleFix" overrides media/lua/shared/translate/en/sandbox.json`, harmless: vanilla's sandbox text still loads. |
| 42.23.0 (Steam build 27379912) | 2026-12-19 | 15: pass | `Mods=ChatBubbleFix` (`feature/log-redraws-mod-option` 323bdf3, 1.1.0). B's Options > Mods > Chat Bubble Fix page showed "Log repaired bubbles" unticked, with its tooltip. After a timeout, B showed A's bubble and logged no `[ChatBubbleFix]` line. Ticked in-game, no restart: A's next bubble showed and B logged `redrawing say bubble from admin: cached player is stale`. After B rejoined, the option was still ticked (`tickbox\|ChatBubbleFix\|LogRedraws\|true` in B's `ModOptions.ini`). B's console has `mod "ChatBubbleFix" overrides media/lua/shared/translate/en/ui.json`, harmless. |
| 42.23.0 (Steam build 27379912) | 2026-12-19 | 16: known limit | `Mods=ChatBubbleFix;ChatBubbleFixTest` (`docs/cough-test-case` working tree, 1.1.1). B rejoined; A's first bubble on B was the helper's cough (server: `[ChatBubbleFixTest] cough for admin: cough`), and B showed `Cough!`. Instead of relogging, A turned invisible and visible again, so B replaced A's object (`Player.isConsistent`), the same as case 8's relog. A's `Test after cough` reached B's chat with no bubble and no redraw line. A timed out the same way again and said `Test after invisible`: B showed the bubble and logged `redrawing say bubble from admin: cached player is stale`. No Lua or `Say hook` errors. |
| | | | |

## Known limits

- Bubbles from container icons (`*name*` for a `media/ui/Container_*` texture) stay as text when redrawn. Item icons
  work.
- Font choice for non-English text is approximate (vanilla checks the loaded Dialogue font's size).
- Messages sent with chat output turned off for their tab don't fire `OnAddMessage`, so they can't be repaired.
- Bubbles Java draws with `Say()` itself, such as another player's sneeze or cough, never pass through Lua, so they
  can't be repaired. If one is a player's first bubble since you connected, later bubbles from that player may also go
  unrepaired until their object is replaced again (never doubled).
