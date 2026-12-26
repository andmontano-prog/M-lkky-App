# Wooden Bowling — polish & backlog tracker

Living list. ✅ done · ⬜ to test / to do · 💡 idea.

## Manage Players (the bench) — built, tested 2026-12-25
Run the app → Home → **Manage players**. Verify each story:

- ✅ **A–Z list** — players grouped by first letter with sticky-ish section headers.
- ✅ **Search** — type a name; list filters; "no match" state shows.
- ✅ **Add player** — type a name + tap ＋; appears in list; duplicate shows an inline error.
- ✅ **Rename (cascade)** — swipe a row → Rename (or open detail → Rename). Confirm the new name shows on their past games + the Leaderboard (stats stay unified).
- ✅ **Delete** — swipe → Delete (confirm). Player leaves the bench; their old games still exist in Games/Leaderboard.
- ✅ **Empty state** — (hard to hit with 32 players) friendly nudge when bench is empty.
- ✅ **Multi-select → Start game** — tap Select, pick 2+, "Start game" opens New Game pre-seeded with them.
- ✅ **Player detail** — tap a row: big avatar, stats (games/wins/win%/best/avg/strikes), recent games, actions.
- ✅ **Sort** — A–Z / Recently played / Most games.
- ✅ **Merge duplicates** — Select 2+ → Merge → pick the name to keep; others fold in (history reassigned).
- ✅ **Pin/favorite** — swipe → Pin; pinned players get a "Pinned" section on top (A–Z mode).
- ⬜ **Accent color** — in detail, tap a swatch; the avatar recolors everywhere. ⚠️ Works on the bench and in detail only; New Game, scoring, Leaderboard and Standings still show the default.

### Known limitations / decisions
- Merge assumes the merged people were **not in the same past game** (merging two seats from one game would collide). Fine for real duplicates; revisit if it bites.
- Rename/Merge rewrite the stored name on historical `GameParticipant` + `winnerName`, so the Leaderboard (name-keyed) stays consistent.
- Delete is **non-destructive to history** by design.

## Backlog / ideas
- 💡 (drop your other ideas here — I'll slot them in)
