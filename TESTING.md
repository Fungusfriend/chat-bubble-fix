# Testing Chat Bubble Fix

The bug only shows with two players, so in-game testing needs two clients on one server. One person can run both on one
PC (below).

## Offline tests

```powershell
.\tests\run-tests.ps1
```

They cover the text port (colour and icon markup, vanilla's quirks), the stale-binding logic, and the `Say()` wrapper,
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
  adds the mod id to `Mods=` while the server is stopped; `-Remove` takes the links out again. Case 18 needs RPChat
  the same way as case 14; the fork (Workshop 3842225127, same mod id and folder) works too.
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
| 1 | [Repro without the fix](#case-1-repro-without-the-fix) | 2026-12-09 |
| 2 | [Fix](#case-2-fix) | 2026-12-20 |
| 3 | [No double bubble](#case-3-no-double-bubble) | 2026-12-20 |
| 4 | [Shout](#case-4-shout) | 2026-12-20 |
| 5 | [Markup matches vanilla](#case-5-markup-matches-vanilla) | 2026-12-20 |
| 6 | [Range](#case-6-range) | 2026-12-20 |
| 7 | [Viewer reconnect resets](#case-7-viewer-reconnect-resets) | 2026-12-20 |
| 8 | [Speaker relogs](#case-8-speaker-relogs) | 2026-12-20 |
| 9 | [Speaker dies and respawns](#case-9-speaker-dies-and-respawns) | 2026-12-20 |
| 10 | [No errors](#case-10-no-errors) | 2026-12-20 |
| 11 | [First message before the player exists](#case-11-first-message-before-the-player-exists) | 2026-12-20 |
| 12 | [Chat mod that cancels vanilla's bubble](#case-12-chat-mod-that-cancels-vanillas-bubble) | 2026-12-20 |
| 13 | [Repro: RPChat without the fix](#case-13-repro-rpchat-without-the-fix) | 2026-12-12 |
| 14 | [Fix: RPChat](#case-14-fix-rpchat) | 2026-12-20 |
| 15 | [Redraw logging is per player, off by default](#case-15-redraw-logging-is-per-player-off-by-default) | 2026-12-19 |
| 16 | [First bubble is a cough](#case-16-first-bubble-is-a-cough) | 2026-12-20 |
| 17 | [Say line check: repeats and range](#case-17-say-line-check-repeats-and-range) | 2026-12-20 |
| 18 | [Old bubble expires as a new one arrives](#case-18-old-bubble-expires-as-a-new-one-arrives) | 2026-12-24 |

### Case 1: Repro without the fix

**Setup:** `Mods=` empty, server restarted.

1. A says something. B sees the bubble.
2. Time A out, then bring A back.
3. A says something. B sees it in chat but **no bubble**.
4. Reconnect B to reset.
5. Repeat with each trigger (invisible, teleport, lag), and note which ones reproduce it.

**Results:**

- **2026-12-07, pass** (42.22.2): Bug reproduced on B (`Mods=` empty).
- **2026-12-09, pass** (42.22.2): Invisible and teleport reproduced again. Lag: freezing B 7 s reproduced it (A
  flickered on B; A's message in chat, no bubble). Freezing A 7 s didn't: A stayed on B and the bubble showed.

### Case 2: Fix

**Setup:** `Mods=ChatBubbleFix`, server restarted, both clients rejoined.

1. Do the same steps as case 1.

**Pass:** after A comes back, B sees A's bubble, and B's console shows the redraw line.

**Results:**

- **2026-12-07, pass** (42.22.2): Invisible 5+ s and teleport away 5+ s: B logged the redraw line and showed the bubble
  both times. Lag trigger not run.
- **2026-12-12, pass** (42.22.2): Invisible, teleport, and lag (B frozen 7 s): B showed A's bubble after each. B's
  console has one `redrawing say bubble from admin: cached player is stale` line per trigger, and no `Say hook error` or
  `IsoPlayer.Say not found` line.
- **2026-12-20, pass** (42.23.0): Run as case 14's run (row above), so with RPChat loaded. Invisible trigger only: B
  showed A's bubbles after the timeout and logged a redraw line for each. Teleport and lag not run; they replace A's
  object the same way, and 1.1.2's check doesn't depend on how.

### Case 3: No double bubble

**Setup:** B must not have timed A out since B joined: a timeout leaves vanilla's cache stale until B reconnects, so
every later message from A is redrawn. After case 2, B disconnects and rejoins first.

1. A speaks several times.

**Pass:** B sees one bubble per message and no redraw line.

**Results:**

- **2026-12-12, pass** (42.22.2): First run, straight after case 2 without B reconnecting, was invalid: B redrew all 9
  of A's messages (one bubble each, no doubles), as the cache was still stale. Re-run after B rejoined: 9 messages, no
  double bubbles, no redraw line in B's console.
- **2026-12-20, pass** (42.23.0): Same session as case 4 and 5's runs: after B rejoined (16:10:23), A's five messages
  before a timeout (16:10:46 to 16:12:47: the markup line yelled and said twice, and `test`) each showed one bubble on B
  with no redraw line. Today's runs of cases 14, 16, and 17 also started with B freshly joined, and B never showed a
  bubble twice.

### Case 4: Shout

1. Time A out, then bring A back.
2. A yells (`/yell` or `/y`; vanilla has no `/shout`).
3. A presses the Shout key (`Q`, the "HEY!" callout). In multiplayer the callout is sent as a shout chat message too,
   so it's repaired the same way.

**Pass:** B sees each bubble from further away (60 tiles instead of 30), and B's console logs `redrawing shout bubble`
for each.

Far away or through walls, part of the line is garbled: vanilla does that to every bubble (`ChatElement.addChatLine`),
redrawn or not.

**Results:**

- **2026-12-12, pass** (42.22.2): After an invisible timeout, A's `/yell` showed on B beyond say range, and so did A's
  `Q` callouts (`HEY!`, `HEY YOU!`, `OVER HERE!`). B logged `redrawing shout bubble from admin: cached player is stale`
  for each yell and callout. A long yell from far away was partly garbled on B, as vanilla garbles distant and
  other-room lines.
- **2026-12-20, pass** (42.23.0): `Mods=ChatBubbleFix` (main bc84b1b, 1.1.2). After a timeout (B: `Player.isConsistent`
  at about 16:08:23), A's yell (server 16:08:44), `Q` callout (`OVER HERE!`, 16:08:50), and a yell from far away
  (16:09:37) each showed on B, and B logged `redrawing shout bubble from admin: cached player is stale` for each.

### Case 5: Markup matches vanilla

**Setup:** B reconnects first (see case 3), so the first bubble is vanilla's.

1. Before a timeout, A says `*red*hot *axe* *waves* *mailbox*`. Note how B's bubble looks: red `hot`, the axe icon,
   `*waves*` as text, and `MailBox` as text (vanilla's bubbles show no container icon; only the chat window does).
2. A yells the same line. It shows its markup as plain tags (`[col=255,0,0]hot [/][img=Axe] ...`): vanilla's shout
   bubbles allow no colors or images.
3. Time A out, then bring A back.
4. A says the line again.

**Pass:** B logs a redraw line, and the redrawn bubble looks the same, except `*mailbox*` instead of `MailBox` (Known
limits).

**Results:**

- **2026-12-12, fail** (42.22.2): B's cache was still stale from case 4, so all three messages were redrawn and B never
  showed vanilla's bubble. The redrawn bubble had red `hot` and `*waves*` as text, but `Item_Axe` as text instead of the
  axe icon (A's own bubble showed the icon). Cause: `Text.lua` emitted `[img=Item_Axe]`, while vanilla emits `[img=Axe]`
  and `TextDrawObject` adds `Item_` when it loads the texture. Fixed on `fix/chat-icon-names`; re-run after deploying
  it.
- **2026-12-12, pass** (42.22.2): Re-run with `fix/chat-icon-names` (c9d0974) deployed, B freshly joined. A's first
  message was vanilla's bubble on B (no redraw line). After a timeout, B redrew A's next two messages (one redraw line
  each), and they looked the same as vanilla's: red `hot`, the axe icon, and `*waves*` as text.
- **2026-12-20, pass** (42.23.0): Same session. Before a timeout, B's vanilla bubbles: said, red `hot`, the axe icon,
  `*waves*` as text, and `MailBox` as text (the chat window showed the mailbox icon); yelled, the markup as plain tags
  (`[col=255,0,0]hot [/][img=Axe] *waves* [img=MailBox]`). After a timeout (about 16:17:26), A said it again (16:17:32):
  B logged `redrawing say bubble from admin: cached player is stale`, and the redrawn bubble looked the same except
  `*mailbox*` for `MailBox`. The yell wasn't repeated after the timeout.

### Case 6: Range

1. Time A out, then bring A back.
2. A walks 40 tiles from B and says something.

**Pass:** B gets neither the chat line nor a bubble (the server only sends say within 30 tiles).

**Results:**

- **2026-12-12, pass** (42.22.2): After case 5's timeout, A spoke from about 20, 30, and 20–30 tiles. B redrew the 20
  and 20–30 tile messages (one redraw line each). The 30 tile message reached neither B's chat nor its log, so no
  bubble. Run at 30 tiles rather than 40.
- **2026-12-20, pass** (42.23.0): Same session, B's cache still stale from case 5. A said `Something` from about 40
  tiles (server 16:25:17): B got no chat line, no bubble, and no redraw line. A then yelled `Something!` from the same
  spot (16:25:30): within shout range, so B redrew it (`redrawing shout bubble from admin: cached player is stale`).

### Case 7: Viewer reconnect resets

**Setup:** run case 2 first.

1. B disconnects and rejoins.
2. A speaks.

**Pass:** one bubble, no redraw line.

**Results:**

- **2026-12-12, pass** (42.22.2): Run as case 3's re-run: after case 2's timeouts, B disconnected and rejoined. Each of
  A's 9 messages showed one bubble on B, with no redraw line.
- **2026-12-20, pass** (42.23.0): Same session. B rejoined (about 16:26:39), and A said `Test case 7` (16:27:04): one
  bubble on B, no redraw line.

### Case 8: Speaker relogs

**Setup:** B reconnects first (see case 3).

1. A speaks once, so B's cache holds A's current player (one bubble, no redraw line).
2. A disconnects and rejoins.
3. A speaks.

**Pass:** B sees one bubble. Expected with a redraw line (B's client built a new player for A, the same as a timeout);
a bubble without one means vanilla handled this path, also a pass, but note it.

**Results:**

- **2026-12-12, not conclusive** (42.22.2): Bubble showed both times, but neither run tested the relog path. Run 1: A
  relogged while B's cache was still stale from case 5, so B's redraw line came from that. Run 2: B relogged, then A
  relogged before speaking, so B's cache was empty and vanilla cached the new player (no redraw line). Re-run with the
  steps now in case 8.
- **2026-12-12, pass** (42.22.2): Re-run: B rejoined, A spoke once (bubble, no redraw line), A relogged and spoke again.
  B showed the bubble and logged `redrawing say bubble from admin: cached player is stale`: the relog leaves vanilla's
  cache stale, and the mod repairs it, as with a timeout.
- **2026-12-20, pass** (42.23.0): `Mods=ChatBubbleFix;ChatBubbleFixTest;RPChat` (`fix/live-bubble-check` working tree,
  1.1.2). B rejoined; A's first message (server 15:41:59) showed on B with no redraw line. A relogged and spoke
  (15:43:04): B showed the bubble and logged `redrawing say bubble from admin: cached player is stale` 17 ms later. The
  five redraw lines just before it, about 4 s apart, are RPChat's typing dots while A typed. No Lua or `Say hook`
  errors.

### Case 9: Speaker dies and respawns

**Setup:** B reconnects first (see case 3).

1. A speaks once, so B's cache holds A's current player (one bubble, no redraw line).
2. A dies and respawns.
3. A speaks.

**Pass:** B sees one bubble, no redraw line (vanilla re-resolves a dead cached player).

**Results:**

- **2026-12-12, not conclusive** (42.22.2): B didn't reconnect after case 8, so its cache still held A's player from
  before the relog. A's messages before death and after respawn were both redrawn (`cached player is stale`), and both
  bubbles showed, but that staleness came from case 8, so the death path wasn't tested. Re-run with the steps now in
  case 9.
- **2026-12-12, pass** (42.22.2): Re-run: B rejoined, A spoke once (bubble, no redraw line), A died and respawned, then
  spoke. B showed one bubble and logged no redraw line: vanilla re-resolved the dead cached player.
- **2026-12-20, pass** (42.23.0): Straight after case 7, whose message put A's current player in B's cache. A died and
  respawned (B: `Player.isConsistent` at about 16:28:09), then said `Test case 9, after respawn` (16:28:55): one bubble
  on B, no redraw line.

### Case 10: No errors

1. Search both clients' `console.txt` for `ChatBubbleFix`, `ERROR`, and `tried to call nil`.

**Pass:** no errors from the mod, and no `IsoPlayer.Say not found` or `Say hook error` line: either means bubbles drawn
with `Say()` aren't repaired.

**Results:**

- **2026-12-12, pass** (42.22.2): Searched both clients' logs from today's two sessions (cases 2–9): no
  `tried to call nil`, `Say hook error`, or `IsoPlayer.Say not found`. The only `ChatBubbleFix` lines are
  `loading ChatBubbleFix`, the redraw lines, and the harmless `AnimSets`/`actiongroups` traces. Every other `ERROR` is
  vanilla (`Player.isConsistent`, fonts, recipes, fluid containers, map data).
- **2026-12-20, pass** (42.23.0): Searched A's and B's `console.txt` from this launch (16:06 on, cases 3 to 9, B joined
  three times). No `tried to call nil`, `attempted index`, `Say hook error`, or `IsoPlayer.Say not found`. The only
  `ChatBubbleFix` lines are `loading ChatBubbleFix`, the `ui.json` override, the redraw lines, and the harmless
  `AnimSets`/`actiongroups` traces. Every `ERROR` is vanilla's: fonts, basements, a recipe, fluid containers, the
  mannequin zone, and `Player.isConsistent`. Today's earlier sessions (cases 2, 8, 14, 16, and 17) were checked the same
  way when they ran.

### Case 11: First message before the player exists

If A's first message after B joins arrives while B's client has no player for A, vanilla caches null and never looks
again, so A never gets bubbles on B.

**Setup:** without the fix, `Mods=` empty (run with case 1). With the fix, run with case 2.

1. A turns invisible next to B.
2. B disconnects and rejoins, so B's cache is empty and A isn't sent to B.
3. A says something.
4. A turns visible, and waits until B can see A.
5. A says something else.

**Repro** (without the fix): B sees both chat lines but no bubble for the second.

**Pass** (with the fix): B sees the second bubble, and the redraw line ends `cached player is null`.

**If B doesn't get the first chat line at all,** the server didn't send it to B: note that, and try A speaking within a
second of B joining instead.

**Results:**

- **2026-12-12, pass (with the fix)** (42.22.2): A invisible next to B, B rejoined. A's first message reached B's chat
  with no bubble (A not present on B). A turned visible and spoke again: B showed the bubble and logged
  `redrawing say bubble from admin: cached player is null`. The run without the fix (`Mods=` empty, with case 1) hasn't
  been done.
- **2026-12-12, pass (without the fix)** (42.22.2): `Mods=` empty, mod removed from all profiles. Same steps: B got both
  chat lines but no bubble for either; B's console has no `ChatBubbleFix` lines. The bug reproduces, and the fix (row
  above) repairs it.
- **2026-12-20, pass (with the fix)** (42.23.0): `Mods=ChatBubbleFix` (main bc84b1b, 1.1.2). A invisible next to B; B
  rejoined (about 16:39:12). A said `Testing case 11` (server 16:39:18): B got the chat line, no bubble, and no redraw
  line. A turned visible (B: `Player.isConsistent` at about 16:39:27) and said `Testing after becoming visible`
  (16:39:34): B showed the bubble and logged `redrawing say bubble from admin: cached player is null` 21 ms later. No
  Lua errors. The run without the fix wasn't repeated.

### Case 12: Chat mod that cancels vanilla's bubble

TICS cancels every vanilla player bubble (`setOverHeadSpeech(false)`) and draws its own, finding the speaker by username
each time.

**Setup:** `Mods=ChatBubbleFix;TICS` (Total Immersive Chat System, Workshop 3366438318, default sandbox options), server
restarted, both clients rejoined.

1. Time A out, then bring A back.
2. A presses the Shout key (`Q`). Vanilla sends the callout as a chat message, TICS cancels its bubble and shows its own
   yell bubble instead.
3. A says `/s hi`. TICS sends that over its own network, not vanilla chat, so Chat Bubble Fix never sees it.

**Pass:** B sees one TICS bubble per message, never a vanilla bubble as well, and B's console has no redraw line.

**Without the fix** (`Mods=TICS`), B also sees every TICS bubble: TICS finds the player itself, so vanilla's stale cache
doesn't affect it.

**Results:**

- **2026-12-12, pass (without the fix)** (42.22.2): `Mods=TICS`, ChatBubbleFix removed from all profiles. A relogged,
  which leaves vanilla's cache stale (case 8), then pressed `Q` three times (`HEY!`, `HEY!`, `OVER HERE!`) and spoke. B
  showed a TICS bubble for each of A's messages. No Lua or TICS errors in B's console. The run with the fix
  (`Mods=ChatBubbleFix;TICS`) hasn't been done.
- **2026-12-12, pass (with the fix)** (42.22.2): `Mods=TICS;ChatBubbleFix` (main 85acbfe; load order doesn't matter, as
  the repair runs a tick after every `OnAddMessage` handler). Both clients loaded both mods. After a timeout, A's `Q`
  callout (`HEY YOU!`) and messages each showed one TICS bubble on B and no vanilla bubble. B's console has no
  `[ChatBubbleFix]` line, so the mod skipped the bubble TICS cancelled, and no Lua errors.
- **2026-12-20, pass (with the fix)** (42.23.0): `Mods=ChatBubbleFix;TICS` (main bc84b1b, 1.1.2; TICS Workshop
  3366438318, same download as 2026-12-12), server restarted, both clients rejoined. After a timeout (B:
  `Player.isConsistent` at about 16:35:56), A's `Q` callout (`HEY!`, server 16:36:24) and `/s hi` each showed one TICS
  bubble on B and no vanilla bubble. B logged no `[ChatBubbleFix]` line, so the mod skipped the bubble TICS cancelled.
  No Lua errors. The run without the fix wasn't repeated: TICS finds the player itself, so it doesn't depend on this
  mod.

### Case 13: Repro: RPChat without the fix

**Setup:** `Mods=RPChat`, server restarted.

1. A says `/s hi`. B sees RPChat's bubble.
2. Time A out, then bring A back.
3. A says `/s hi again`. B sees it in chat but **no bubble**.
4. Also try `/me waves` and typing without sending (RPChat's typing dots, sandbox `EnableTextBubbles`).

If B still sees the bubbles, RPChat isn't affected, and case 14 only checks for double bubbles.

**Results:**

- **2026-12-12, pass** (42.22.2): `Mods=RPChat` (Workshop 3665391951, folder `SC_RPC42`), ChatBubbleFix removed. A's
  first `/s hi` showed RPChat's bubble on B. B then timed A out (`Player.isConsistent` at about 22:46). After that,
  `/s hi again` and `/me waves` showed in B's chat but with no bubble, and RPChat's typing dots didn't show either.
  RPChat is affected: it draws its bubbles and dots with `Say()` on the player from `getOnlinePlayers()`, which goes
  through vanilla's stale say chat cache. Its say also goes out as a vanilla say message formatted as a radio line
  (`• [Male voice] h-szzt-i` in the server log), whose bubble RPChat cancels. No Lua errors.

### Case 14: Fix: RPChat

**Setup:** `Mods=ChatBubbleFix;RPChat`, server restarted, both clients rejoined.

1. Before a timeout, A says `/s hi`. B sees one bubble and no redraw line.
2. Time A out, then bring A back.
3. Repeat case 13's messages.

**Pass:** B sees one bubble for each, and B's console shows
`redrawing say bubble from admin: cached player is stale` for each.

RPChat's typing dots (sandbox `EnableTextBubbles`) log a redraw line every few seconds while A types: expected.

**Results:**

- **2026-12-12, pass** (42.22.2): `Mods=RPChat;ChatBubbleFix` (main 85acbfe), server restarted, both clients rejoined.
  Before a timeout, A's `/s hi` showed one bubble on B with no redraw line. B then timed A out (`Player.isConsistent` at
  about 22:51:48). After that, B showed a bubble for each of A's messages and logged five
  `redrawing say bubble from admin: cached player is stale` lines within 9 s: one at the time of `/s hi again`, the rest
  fitting `/me waves` and RPChat's typing dots. No `Say hook error`, `IsoPlayer.Say not found`, or Lua errors. With case
  13, this shows `SayHook.lua` repairs bubbles RPChat draws with `Say()`.
- **2026-12-20, pass** (42.23.0): `Mods=ChatBubbleFix;ChatBubbleFixTest;RPChat` (`fix/live-bubble-check` working tree,
  1.1.2; RPChat Workshop 3665391951 linked; the helper unused), server restarted, both clients rejoined. Before a
  timeout, A's `/s hi` (server 15:37:37) showed one bubble on B with no redraw line. B then lost A
  (`Player.isConsistent` at about 15:38:39). After that, B showed one bubble for each of A's messages and RPChat's
  typing dots, and logged seven `redrawing say bubble from admin: cached player is stale` lines in 38 s: one 23 ms after
  the server got `/s hi again`, the rest fitting `/me waves` and the typing dots. No Lua or `Say hook` errors.

### Case 15: Redraw logging is per player, off by default

**Setup:** `Mods=ChatBubbleFix`. Before starting B, remove the `tickbox|ChatBubbleFix|LogRedraws|...` line from B's
`Lua\ModOptions.ini` (or delete the file, which also resets other mods' options).

1. B joins and opens Options > Mods. A Chat Bubble Fix page shows "Log repaired bubbles", unticked, with its tooltip.
2. Time A out, then bring A back.
3. A says something. B sees the bubble, and B's console has no `[ChatBubbleFix] redrawing` line.
4. Without leaving the game or restarting the server, B ticks the option and applies.
5. Time A out again, then bring A back.
6. A speaks. The bubble shows and B logs the redraw line, so the change takes effect at once.
7. B quits and rejoins. The option is still ticked.

Untick it again afterwards if other cases need it off; the setup above leaves it on.

**Results:**

- **2026-12-13, pass** (42.22.2): `Mods=ChatBubbleFix` (`docs/release-prep` f7d0ffc, 0.2.0). Off: `LogRedraws = false`
  in `servertest_SandboxVars.lua`; A's Sandbox Options page showed "Log repaired bubbles" unticked, and B listed
  `LogRedraws false` on joining. After a timeout, B showed A's bubbles and logged no `[ChatBubbleFix]` line. On: ticked
  on A's Sandbox Options page, which saved `LogRedraws = true`, server restarted, both rejoined (B listed
  `LogRedraws true`). After a timeout, B showed A's bubble and logged
  `redrawing say bubble from admin: cached player is stale`. No Lua errors either run. B's console also has
  `mod "ChatBubbleFix" overrides media/lua/shared/translate/en/sandbox.json`, harmless: vanilla's sandbox text still
  loads.
- **2026-12-19, pass** (42.23.0): `Mods=ChatBubbleFix` (`feature/log-redraws-mod-option` 323bdf3, 1.1.0). B's Options >
  Mods > Chat Bubble Fix page showed "Log repaired bubbles" unticked, with its tooltip. After a timeout, B showed A's
  bubble and logged no `[ChatBubbleFix]` line. Ticked in-game, no restart: A's next bubble showed and B logged
  `redrawing say bubble from admin: cached player is stale`. After B rejoined, the option was still ticked
  (`tickbox|ChatBubbleFix|LogRedraws|true` in B's `ModOptions.ini`). B's console has
  `mod "ChatBubbleFix" overrides media/lua/shared/translate/en/ui.json`, harmless.

### Case 16: First bubble is a cough

Java draws a remote player's cough or sneeze bubble with `Say()` itself, so the mod never sees it (Known limits). If
it's A's first bubble on B since B joined, vanilla's cache binds A's object then, and the mod's copy of the cache
doesn't.

Only the server can make A cough for B: in multiplayer, colds and coughs run on the server, and a cough triggered from
A's own Lua console or debug menu never reaches B (and leaves A coughing nonstop). So this case uses the test helper
(see setup).

**Setup:**

- `Mods=ChatBubbleFix;ChatBubbleFixTest` only (a chat mod's typing dots or other `Say()` bubbles would come first),
  server restarted.
- A starts the game with `-debug`, for the Lua console.
- A's character has no cold and isn't a Smoker, so no natural cough comes first.

1. B disconnects and rejoins. A doesn't speak, emote, or shout.
2. A runs this in the Lua console:

   ```lua
   sendClientCommand("ChatBubbleFixTest", "cough", {})
   ```

   The server's console logs `[ChatBubbleFixTest] cough for admin: cough` (or `sneeze`), and B sees a `Cough!` or
   `Ah-choo!` bubble over A and hears it.
3. A disconnects and rejoins, as in case 8, or times out on B (invisible 5+ s, then visible). Either replaces A's object
   on B.
4. A says something, waits 5 s, and says something else.
5. Time A out (invisible), then bring A back.
6. A speaks again. B shows the bubble with a redraw line.

**Pass** (expected since 1.1.2, which checks the live player's say line): in step 4, B sees a bubble for both messages
and logs a redraw line for each.

**Known limit** (1.1.1 and earlier): in step 4, B sees both in chat but no bubble and no redraw line.

**If B shows no cough bubble:** no helper line in the server's console means the helper didn't load (look for
`loading ChatBubbleFixTest`); a helper line means the server sent it, so note that B didn't show it.

**Results:**

- **2026-12-19, known limit** (42.23.0): `Mods=ChatBubbleFix;ChatBubbleFixTest` (`docs/cough-test-case` working tree,
  1.1.1). B rejoined; A's first bubble on B was the helper's cough (server:
  `[ChatBubbleFixTest] cough for admin: cough`), and B showed `Cough!`. Instead of relogging, A turned invisible and
  visible again, so B replaced A's object (`Player.isConsistent`), the same as case 8's relog. A's `Test after cough`
  reached B's chat with no bubble and no redraw line. A timed out the same way again and said `Test after invisible`: B
  showed the bubble and logged `redrawing say bubble from admin: cached player is stale`. No Lua or `Say hook` errors.
- **2026-12-20, pass** (42.23.0): `Mods=ChatBubbleFix;ChatBubbleFixTest` (`fix/live-bubble-check` working tree, 1.1.2).
  B rejoined; A's first bubble on B was the helper's cough, and B showed it. A turned invisible for 5+ s, then visible
  (B: `Player.isConsistent`), spoke, and spoke again 5+ s later. B showed both bubbles and logged
  `redrawing say bubble from admin: cached player is stale` for each. The helper's later coughs (two in the server's
  console) played their sound on B but showed no bubble: vanilla's cache still holds A's old object, and Java's own
  `Say()` can't be repaired (Known limits). No Lua or `Say hook` errors.

### Case 17: Say line check: repeats and range

Since 1.1.2 the repair checks whether Java's draw changed the live player's say line, and falls back to its copy of the
cache when it can't tell. This checks the spots where it can't.

**Setup:** `Mods=ChatBubbleFix`. B rejoins.

1. A says `hello`, then `hello` again. B shows both, and logs no redraw line.
2. A walks into a building about 20 tiles from B, who stays outdoors (inside to outside halves the bubble's range,
   PZ-NOTES "Chat bubbles garble"), and says `far`. B gets it in chat with no bubble and logs no redraw line. If B gets
   no chat line, move A closer: the server only sends say messages within 30 tiles.
3. A comes back outdoors near B.
4. Time A out, then bring A back.
5. A says `hello` twice. B shows both, never a third `hello` line, and logs one redraw line for each message.

A bubble keeps a few lines, so the second `hello` stacks with the first; a double draw would show a third. The logs are
the surer check: the server's console logs each message (`Got message:ChatMessage{... text='hello'}`), and B's redraw
lines must match those one for one.

**Results:**

- **2026-12-20, pass** (42.23.0): `Mods=ChatBubbleFix;ChatBubbleFixTest` (`fix/live-bubble-check` working tree, 1.1.2;
  the helper was loaded but unused). B rejoined. A's two `hello` messages (server 15:21:11 and 15:21:17) showed on B
  with no redraw line. A's `far` from a building about 20 tiles away (15:23:07) reached B's chat with no bubble and no
  redraw line. B then lost A (`Player.isConsistent` at about 15:24:30), and A's next three `hello` messages (15:24:37,
  15:24:44, and 15:26:03) each showed on B with one `redrawing say bubble from admin: cached player is stale` line:
  three messages, three redraw lines, so none was drawn twice. No Lua or `Say hook` errors.

### Case 18: Old bubble expires as a new one arrives

Before 1.1.4, if A's previous bubble on B expired in the same frame as a new one arrived, the repair took the cleared
say line for Java's draw, and stopped repairing A's bubbles until B got a new object for A.

That needs a bubble to arrive in the frame in which the previous one expires, about 2.62 s after it was drawn, so typing
by hand almost never hits it. The line in step 4 makes A send RPChat's typing dots every 2.5 to 2.75 s instead.

**Setup:**

- `Mods=ChatBubbleFix;RPChat`, server restarted, both clients rejoined.
- B's framerate at 24 (Options > Display): at 60 or more, the server's timing can miss that frame every time.
- A in debug mode, for the Lua console. A and B next to each other outdoors.
- If either character is new, rejoin once first: RPChat shows no message bubbles for a new character until then.

1. A says `one`. B sees the bubble.
2. Time A out (invisible), then bring A back.
3. A says `two`. B sees the bubble and logs a redraw line.
4. A runs this in the Lua console, only once per join, or A sends double dots:

   ```lua
   BubbleGapNext=0; BubbleGapOn=true; Events.OnTick.Add(function() if BubbleGapOn and getTimestampMs()>=BubbleGapNext then BubbleGapNext=getTimestampMs()+2500+ZombRand(250); SC.RPChat:transmitBubble() end end)
   ```

5. Leave it running for 10 minutes without typing in chat. `BubbleGapOn=false` stops it, and
   `BubbleGapNext=0; BubbleGapOn=true` starts it again.
6. A runs `BubbleGapOn=false` and waits 10 s.
7. A says `three`.
8. Set B's framerate back.

**Pass:** in step 5, B keeps showing the dots, with a redraw line for each, to the end. In step 7, B sees the bubble and
logs a redraw line.

**Check that the run hit the frame:** look for redraw lines whose frame counts (`f:` in B's `DebugLog.txt`) are 63 apart
at 24 fps. If there are none, run it longer.

**Repro** (1.1.3 and earlier): the dots and redraw lines stop for good, usually within minutes, and `three` shows in B's
chat with no bubble or redraw line until A is timed out again.

**Results:**

- **2026-12-24, repro (before the fix)** (42.23.0): 1.1.2 deployed (its `StaleFix.lua` is the same as 1.1.3's), with
  RPChat's fork (Workshop 3842225127), SnackDineGorge, and SipGulpChug; B at 24 fps. After the timeout, B showed and
  redrew `two`. The helper's dots were redrawn 34 times (11:28:41 to 11:30:08), 61, 62, 64, 65, or 66 frames apart,
  never 63, then stopped. A's next two messages (11:30:38 and 11:30:50) reached B's chat with no bubble and no redraw
  line. After another timeout (B: `Player.isConsistent` at 11:31:17), A's next message showed with a redraw line. The
  run with the fix hasn't been done.
- **2026-12-24, pass** (42.23.0): `Mods=ChatBubbleFix;SnackDineGorge;SipGulpChug;RPChat` (`fix/bubble-expiry-gap`
  working tree, 1.1.4; RPChat's fork, Workshop 3842225127), B at 24 fps. After the timeout (B: `Player.isConsistent` at
  11:45:44), B showed and redrew `two`. The helper then ran for 10 minutes: B showed the dots throughout and logged 230
  redraw lines (11:46:14 to 11:56:16), 60 to 66 frames apart with no longer gap, so none was missed. 31 of them came
  exactly 63 frames after the one before, the frame that stopped the repair in the run before the fix. `three` (server
  11:56:27) showed with a redraw line. No `Say hook error` or `IsoPlayer.Say not found` line.

## Results

Every run, oldest first. The notes for each are under its case, where "row above" means the row above in
this table.

| Build | Date | Case | Result |
|---|---|---|---|
| 42.22.2 (Steam build 26486631) | 2026-12-07 | 1 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-07 | 2 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-09 | 1 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 2 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 3 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 7 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 4 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 5 | fail |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 5 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 6 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 8 | not conclusive |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 8 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 9 | not conclusive |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 9 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 10 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 11 | pass (with the fix) |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 11 | pass (without the fix) |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 12 | pass (without the fix) |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 12 | pass (with the fix) |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 13 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-12 | 14 | pass |
| 42.22.2 (Steam build 26486631) | 2026-12-13 | 15 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-19 | 15 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-19 | 16 | known limit |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 16 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 17 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 14 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 2 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 8 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 4 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 3 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 5 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 6 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 7 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 9 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 10 | pass |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 12 | pass (with the fix) |
| 42.23.0 (Steam build 27379912) | 2026-12-20 | 11 | pass (with the fix) |
| 42.23.0 (Steam build 27379912) | 2026-12-24 | 18 | repro (before the fix) |
| 42.23.0 (Steam build 27379912) | 2026-12-24 | 18 | pass |

## Known limits

- Container names (like `*mailbox*`) don't show an icon in vanilla's bubbles either (only in the chat window): vanilla
  shows `MailBox`, a redrawn bubble shows `*mailbox*`. Item icons work.
- Font choice for non-English text is approximate (vanilla checks the loaded Dialogue font's size).
- Messages sent with chat output turned off for their tab don't fire `OnAddMessage`, so they can't be repaired.
- Bubbles Java draws with `Say()` itself, such as another player's sneeze or cough, never pass through Lua, so they
  can't be repaired. After a timeout, they don't show at all, though their sound still plays. Since 1.1.2 the bubbles
  after them are repaired as usual (case 16); before, a first-bubble cough could leave that player's bubbles
  unrepaired until their object was replaced again.
- A redraw line can appear for a speaker who's out of the bubble's range on B, on their first bubble since B
  connected or after a cough or sneeze: the repair can't tell out of range from a stale object then. The redraw draws
  nothing, as the game drops out-of-range bubbles the same way, and the speaker's next bubble in range sets it right.
- Another mod drawing a bubble on the same remote player in the same tick as a vanilla bubble looks like Java's draw.
  The repair then trusts that player's cache entry, so their bubbles can go missing until their object is replaced
  again.
