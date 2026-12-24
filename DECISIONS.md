# Decisions

Why Chat Bubble Fix is the way it is: the reason, what was rejected, and who decided. What the mod does is in the
README. Decisions that apply to every Fungusfriend mod (licensing, layout, testing) are in
[pz-tools `DECISIONS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/DECISIONS.md).

One entry per decision. Add new entries at the end. When a decision changes, add a new entry and mark the old one
superseded rather than editing it. "By" is "Fungusfriend" for Fungusfriend's own instructions, "Claude, accepted by
Fungusfriend" when Claude Code proposed it and Fungusfriend agreed, and "Claude, not explicitly approved" when Claude
decided and Fungusfriend hasn't confirmed. Entries up to 2026-12-08 were backfilled from a review of the work
sessions; where the review gave no date, the range of possible dates is shown.

A superseded entry gets a strikethrough on its heading and, as its first line, a **Status:** line saying when and by
what it was superseded, with a link. Don't otherwise change the heading: GitHub builds the anchor from the heading
text, so an emoji or added word would break links to the entry.

```markdown
### ~~Old decision~~

- **Status:** ❌ Superseded 2026-12-08 by [New decision](#new-decision).
- **Date:** ...
```

---

### Fix stale say and shout bubbles

- **Date:** 2026-12-07
- **Decision:** Fix say and shout bubbles that go to a stale remote player.
- **Reason:** The purpose of the mod.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Small, client-only, and separate from the RP chat mod

- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** The fix is its own small, client-only mod. fungal-rp-chat requires it.
- **Reason:** The mod can (and is recommended to) be used in conjunction with any RP chat mod, as there are many
  options. My chat mod requires it because many of its features rely on chat bubbles working.
- **Rejected:** Building the fix into fungal-rp-chat.
- **By:** Claude, accepted by Fungusfriend

### Redrawn bubbles look like vanilla's

- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** Bubbles the mod redraws must look exactly like vanilla's, so the mod uses a port of vanilla's bubble
  text parser (`Text.lua`).
- **Reason:** This is the most unobtrusive way to fix it.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~The redraw always logs~~

- **Status:** ❌ Superseded 2026-12-13 by [Log repaired bubbles behind a sandbox option](#log-repaired-bubbles-behind-a-sandbox-option)
- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** Every redraw writes a log line, not only in debug mode.
- **Reason:** Testers can see it in a player's `console.txt`.
- **Rejected:** Logging only in debug mode.
- **By:** Fungusfriend

### Test roles

- **Date:** Not recorded (2026-12-07 to 2026-12-08)
- **Decision:** In tests, client B is the viewer and a non-admin; client A is the admin who speaks.
- **Reason:** Admin viewers never hit the bug.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### Text.lua is not GPL

- **Date:** 2026-12-08
- **Decision:** `Text.lua` (the port of `ChatUtility.parseStringForChatBubble`) is (C) The Indie Stone, not GPL, with a
  GPLv3 section 7 additional permission in its header and the README.
- **Reason:** It is ported game code. See "Ported game code is not GPL" in pz-tools.
- **Rejected:** Keeping it under the GPL.
- **By:** Fungusfriend

### Bubbles.FORMATS stays GPL

- **Date:** 2026-12-08
- **Decision:** `Bubbles.FORMATS` stays in a GPL file.
- **Reason:** It holds vanilla default values, which are facts, not code.
- **Rejected:** Moving it into a non-GPL file.
- **By:** Claude, not explicitly approved (Fungusfriend didn't object)

### Retire the fix when vanilla fixes the bug

- **Date:** 2026-12-09
- **Decision:** If vanilla fixes the stale say and shout bubbles, the fix is retired, not kept.
- **Reason:** This is basic cleanup. No need for a mod that fixes something that's not broken.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### ~~Fungal RP Chat drops the dependency before the fix is retired~~

- **Status:** ❌ Superseded 2026-12-11 by
  [The repair skips bubbles other chat mods cancel](#the-repair-skips-bubbles-other-chat-mods-cancel).
- **Date:** 2026-12-09
- **Decision:** If and when The Indie Stone fixes the stale bubbles, Fungal RP Chat is updated to stop requiring
  Chat Bubble Fix, so retiring this mod doesn't break it.
- **Reason:** Fungal RP Chat draws its bubbles through `ChatBubbleFix.Bubbles` and `ChatBubbleFix.Text`.
- **Rejected:** None recorded.
- **By:** Fungusfriend

### The repair skips bubbles other chat mods cancel

- **Date:** 2026-12-11
- **Decision:** The repair runs a tick after `OnAddMessage`, once every handler has run, and skips a message whose
  overhead speech another mod turned off (`setOverHeadSpeech(false)`). A chat mod that cancels vanilla's bubble and
  draws its own needs no flag or dependency. Fungal RP Chat no longer requires this mod or turns it off, so the
  "fungal-rp-chat requires it" part of
  [Small, client-only, and separate from the RP chat mod](#small-client-only-and-separate-from-the-rp-chat-mod) no
  longer holds; the rest of that entry stands.
- **Reason:** Keep the mods independent, and keep this mod compatible with other chat mods without them having to
  turn it off. Fungusfriend may also move it into Reishi Balm, which is simpler with nothing depending on it.
- **Rejected:** Fungal RP Chat keeping a soft off switch (`ChatBubbleFix.enabled = false`); leaving double bubbles
  possible when both mods run until a later fix. Both offered by Claude.
- **By:** Fungusfriend, answering Claude's question

### Repair bubbles drawn with Say()

- **Date:** 2026-12-11
- **Decision:** Wrap `IsoPlayer:Say` in Lua (`SayHook.lua`) so bubbles drawn with `Say()` are repaired too. The
  wrapper calls the original unchanged, mirrors which calls reach the say chat's cache, and queues them with the
  `OnAddMessage` messages. Bubbles Java draws with `Say()` itself (a remote player's sneeze or cough) stay
  unrepaired.
- **Reason:** A compatibility check against RPChat (Workshop 3665391951) found it cancels vanilla's say and shout
  bubbles and draws its own with `Say()`, which goes through the same stale cache but fires no `OnAddMessage`, so the
  fix never saw them. Wrapping `Say` was the only option in this mod's control.
- **Rejected:** Asking RPChat's author to draw on the live player or call `ChatBubbleFix.Bubbles.show` (cleaner, but
  depends on them; RPChat's code can't be redistributed); only documenting that `Say()` bubbles aren't covered. All
  three offered by Claude.
- **By:** Fungusfriend, answering Claude's proposal

### Test other chat mods with TICS, not Fungal RP Chat

- **Date:** 2026-12-12
- **Decision:** `TESTING.md` case 12 (a chat mod that cancels vanilla's bubble and draws its own) runs with Total
  Immersive Chat System (TICS, Workshop 3366438318) instead of Fungal RP Chat.
- **Reason:** Fungal RP Chat is untested, so a failure could be its bug rather than this mod's; a mod already on the
  Workshop is a better reference. TICS cancels every vanilla player bubble and draws its own without `Say()`, so it
  doesn't overlap the RPChat cases (13 and 14).
- **Rejected:** buffy's roleplay chat+ (Language Journals, 3769283136), which draws with `Say()` like RPChat;
  B42 RP Chat by Hornet (3775749548), which doesn't cancel vanilla's bubble. Both offered by Claude.
- **By:** Fungusfriend, accepting Claude's recommendation

### Keep the redraw instead of repairing the cache

- **Date:** 2026-12-12
- **Decision:** The fix keeps redrawing bubbles that went to a stale player rather than getting the cache repaired.
  Lua can't clear or edit the cache (build 26486631): `RangeBasedChat` isn't exposed to Lua, `ChatBase` has no
  `Init()`, and the reflection functions only work in debug mode. The only way in is indirect: set the stale
  object's health below 0, so Java's `isDead()` check looks the speaker up again and replaces the entry.
- **Reason:** Other options are risky, and the existing solution, while not direct, is not costly.
- **Rejected:** Marking the stale object dead in `OnAddMessage` and before `Say()`, keeping the redraw only for
  entries cached as null (Claude's recommendation); also marking it each tick, which would cover the sneeze and cough
  bubbles Java draws with `Say()` but risks a null pointer error in vanilla code if the live object is gone when the
  bubble is drawn. Both offered by Claude.
- **By:** Fungusfriend, answering Claude's proposal

### Use a Flaticon icon as the mod icon

- **Date:** 2026-12-12
- **Decision:** The mod's `icon=` is Vectors Market's three chat bubbles icon from Flaticon, credited on the Workshop
  page ("Mod icon made by Vectors Market from www.flaticon.com"). The icon isn't covered by the GPL; the README says
  so. It ships as `common/chatbubblefix_icon.png`, resized to 32×32, as pz-tools' `WORKSHOP-PAGE.md` advises.
- **Reason:** The icon clearly individualizes the mod with a small, colorful image and hints at its purpose with the
  multiple chat bubbles.
- **Rejected:** Not recorded.
- **By:** Fungusfriend

### ~~Log repaired bubbles behind a sandbox option~~

- **Status:** ❌ Superseded 2026-12-17 by [Log repaired bubbles with a per-player mod option](#log-repaired-bubbles-with-a-per-player-mod-option)
- **Date:** 2026-12-13
- **Decision:** The redraw line is logged only when the "Log repaired bubbles" sandbox option
  (`SandboxVars.ChatBubbleFix.LogRedraws`) is on, default off, or in debug mode. `TESTING.md` turns it on for the
  in-game cases.
- **Reason:** Logging every redraw would fill a busy server's player logs, especially with a chat mod that draws
  typing indicators as bubbles.
- **Rejected:** A per-player tick box in Options > Mods (Claude's recommendation); debug mode only, which client B
  can't use as an ordinary player, so the test cases couldn't see the line. Both offered by Claude.
- **By:** Fungusfriend, answering Claude's proposal

### Log repaired bubbles with a per-player mod option

- **Date:** 2026-12-17
- **Decision:** The "Log repaired bubbles" setting moves from a sandbox option to a tick box on a Chat Bubble Fix
  page in Options > Mods (`Options.lua`, `PZAPI.ModOptions`), default off, set by each player for their own game.
  The sandbox option (`SandboxVars.ChatBubbleFix.LogRedraws`) is removed. Debug mode still logs every redraw.
  The version goes to 1.1.0 (MINOR), although the house rules make removing a sandbox option MAJOR: the option only
  controlled logging and was off by default, so removing it changes nothing players see.
- **Reason:** A server admin has no good reason to turn logging on for every client. A player's own option lets the
  author test on any server running the mod without disturbing anyone: it takes effect at once, while a sandbox
  option takes two server restarts per test (on, then off), and a mod update only one. A sandbox option also fills
  every player's log while it's on, not just the tester's. The options page also shows players that the mod is
  installed.
- **Rejected:** Keeping the sandbox option, for the reasons above.
- **By:** Fungusfriend

### Check the live player's say line before trusting the copy of the cache

- **Date:** 2026-12-20
- **Decision:** The repair decides whether to redraw a bubble by checking where Java drew it, not only by its copy of
  Java's cache. Just before Java draws (`OnAddMessage`, or `SayHook.lua` before the original `Say()`), it notes the
  live player's say line, and on the next tick checks whether Java's draw changed it: `ChatElement.addChatLine` sets
  the say line of the object it draws on, when a local player is in range (build 27379912). Unchanged means the bubble
  went to another object, so it's redrawn on the live player. The copy is kept for the cases the line can't tell
  apart: the same text twice in a row, and out of range, where an unchanged line with the copy holding the live
  player isn't redrawn. Version 1.1.2 (PATCH, a bug fix).
- **Reason:** The copy misses bindings Java makes by itself: when a remote player's cough or sneeze (drawn by Java
  with `Say()`) was their first bubble since you connected, and their object was then replaced, their bubbles went
  unrepaired until the next replacement (`TESTING.md` case 16, run 2026-12-19). That may also be why one player's
  bubbles kept going missing on the author's server.
- **Rejected:** Not recorded.
- **By:** Fungusfriend

### Don't take an expired bubble for Java's draw

- **Date:** 2026-12-24
- **Decision:** The say line check counts a change as Java's draw on the live player only when the line changed to new
  text. A line that's gone (nil) means the player's previous bubble expired between the two readings, so it's handled
  like an unchanged line: redrawn, unless the copy of the cache says Java holds the live player. Version 1.1.4 (PATCH,
  a bug fix).
- **Reason:** `ChatElement.addChatLine` always sets text, and `updateChatLines` clears it when the bubble expires (build
  27379912). When that happened in the frame a new bubble arrived, the repair took the cleared line for a draw, marked
  the live player as the one Java holds, and left that player's later bubbles unrepaired until their object was
  replaced. Reproduced in game on 2026-12-24 (`TESTING.md` case 18).
- **Rejected:** Including a workaround for RPChat's new-character bug in the same change. No reason recorded.
- **By:** Fungusfriend, accepting Claude's proposal

### A section per test case in TESTING.md

- **Date:** 2026-12-24
- **Decision:** Each in-game case in `TESTING.md` is its own section, with numbered steps, a **Pass** line, and the notes
  from its past runs. A short index table links the cases and gives each one's last run, and the Results table keeps
  only the build, date, case, and result. Case numbers and the wording of past notes are unchanged. Version 1.1.5
  (PATCH), as the cases' steps are reworded.
- **Reason:** The cases were table cells with long descriptions and no line breaks, which made them hard to read.
- **Rejected:** Numbered lists as HTML inside the table cells: each case would still be one very long line in the file,
  hard to edit and review, in a narrow column.
- **By:** Fungusfriend, accepting Claude's proposal
