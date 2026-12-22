# Changelog

Changes to Chat Bubble Fix in each release, newest first. A release is a Steam Workshop upload.

How versions work:

- The version is `MAJOR.MINOR.PATCH` in the `modversion=` line of
  [`Contents/mods/ChatBubbleFix/42/mod.info`](Contents/mods/ChatBubbleFix/42/mod.info).
  The game's Mods screen shows it as the mod's version.
- Every update bumps it, before 1.0.0 too: MINOR for adding, removing, or significantly changing a feature, PATCH for
  a bug fix or a change that doesn't affect mechanics (e.g. a label typo), MAJOR only for a change that can break
  things for players (saves, sandbox options, the mod id or `require=`, a removed feature, or the multiplayer setup).
  Updates between releases add no entry here.
- A release ships the version `modversion=` has by then (the first release is 1.0.0). It adds an entry here, headed
  `## X.Y.Z (Month Day, Year)`, and tags the released commit `vX.Y.Z` in Git.
  The entry covers everything since the last release, written for players, so it can be pasted into the upload's
  change notes. Its text starts with the version too (`vX.Y.Z - <summary>`), since Steam heads each change note with
  the date, not the version, and each paragraph and bullet is one unwrapped line, so it pastes without broken words.

The full rules and release steps are in pz-tools'
[PZ-NOTES.md](https://github.com/Fungusfriend/pz-tools/blob/main/docs/PZ-NOTES.md#house-rules-fungusfriend).

## 1.1.3 (December 21, 2026)

v1.1.3 - Repairs more missing bubbles, and the logging option is now each player's own.

- If the first bubble you saw from a player was a sneeze or cough, their later bubbles are now repaired after they time out or log back in. Before, they could stay missing until that player timed out or logged in again.
- "Log repaired bubbles" moved from the server's Sandbox options to Options > Mods > Chat Bubble Fix. Each player turns it on for their own game, and it takes effect at once. The Sandbox option is gone.
- Tested on Build 42.23.

## 1.0.0 (December 13, 2026)

v1.0.0 - First release.

- In multiplayer, brings back other players' chat bubbles that stop showing after they teleport, go invisible, leave your area and come back, or log out and back in, or after your own game freezes or lags for a few seconds. Works for talking and for shouts, both typed with /yell and called out with the Shout key.
- Repaired bubbles look like vanilla's: same colors, item icons, font, and range (30 tiles for talking, 60 for shouts). The mod only steps in when vanilla's bubble would be lost, so you never get two.
- Works with chat mods. It leaves bubbles alone when a mod such as Total Immersive Chat System draws its own, and repairs the bubbles and typing dots that mods such as RPChat draw with the game's Say function.
- Sandbox option "Log repaired bubbles" (default off): each player's game writes a line to its console.txt for every bubble it brings back. For testing; leave it off on a busy server.
