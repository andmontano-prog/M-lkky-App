# CLAUDE.md — Wooden Bowling

Context for any Claude Code session working on this repo. Read this first.

## What this is
**Wooden Bowling** — a genuinely better iOS scorekeeper for the Finnish lawn game
**Mölkky**. Fully **local & offline**: no account, no backend, no network. Everything
lives on-device (SwiftData). Built by Andres Montano (a product designer — hold a high
visual/polish bar).

- Bundle ID: `com.andres.molkkygo` (registered in App Store Connect — **do not change**)
- Version: `MARKETING_VERSION = 0.1`, build via `CURRENT_PROJECT_VERSION`
- Target: iOS 17+, Xcode 16+ (project uses synchronized file groups, `objectVersion = 77`)

## Brand / design system
Heritage lawn-sport aesthetic: deep forest green + electric chartreuse + warm cream.
- Palette: `MolkkyApp/DesignSystem/Palette.swift` (forest `#0C3B2E`, lime `#E6FF4B`,
  cream `#F9F7F2`, sage, ink, danger, etc.)
- Fonts (`.molkkyHeader`, `.suseExtraLight/SemiBold/ExtraBold`): Momo Signature
  (connected cursive — headers) + SUSE (UI). Files in `MolkkyApp/Resources/Fonts/`,
  registered via Info.plist. **Momo is a connected script — never split per-character.**
- The home header is a looping Lottie (`Resources/game-names.json`, player: `lottie-spm`)
  that handwrites six game names. Don't edit the JSON: change `tools/game-names/` and
  rebuild (steps at the top of its `build.py`). The static wordmark asset is unused.
- `MomoScriptReveal` (`DesignSystem/Components.swift`) = the "writing-on" header reveal.

## Architecture
- `MolkkyApp/Models/` — `Game`, `GameParticipant` (stores player **name as a string**),
  `Player` (@Attribute(.unique) name, lastPlayedAt, isPinned, accentHex).
- `MolkkyApp/Engine/` — `ScoringEngine` (throw 0–12, overshoot resets to
  min(overshootReset, scoreToWin-1), 3 consecutive misses → eliminated), `GameController`.
- `MolkkyApp/Screens/` — Home, NewGameSetup, Scoring, GamesList, **Leaderboard**,
  **ManagePlayers**, Settings, Rules, Splash, Overlays. Nav via `GameFlow` enum +
  `gameFlowDestinations` (`RootTabView.swift`).
- Stats are **name-keyed**: `LeaderboardStat.build(players:games:)` matches
  `GameParticipant.name`. So **rename/merge must cascade the name** across
  `participant.name` and `game.winnerName` (see `ManagePlayersView`).

## Current state (built & on `main`)
- Home redesign: handwritten game-name header + animated headers.
- Leaderboard tab (ranked by fewest rounds-to-win, then wins; accuracy/avg/strikes).
- **Manage Players bench**: A–Z list, search, add, rename (cascading), delete
  (non-destructive to history), multi-select → start game, merge duplicates, pin,
  per-player accent colors, player detail with career stats. **Currently under test** —
  see `POLISH.md` for the per-story checklist.

## The dev loop (local — this is why we run Claude Code on the Mac)
Build, run, and **screenshot the simulator yourself** to verify visual work:
```bash
# build for a simulator
xcodebuild -scheme MolkkyApp -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -derivedDataPath .build build

# boot sim + install + launch
xcrun simctl boot "iPhone 16" 2>/dev/null; open -a Simulator
xcrun simctl install booted .build/Build/Products/Debug-iphonesimulator/MolkkyApp.app
xcrun simctl launch booted com.andres.molkkygo

# capture what it looks like, then view the PNG
xcrun simctl io booted screenshot /tmp/wb.png
```
Always verify visual changes with a screenshot before saying they're done. `.build/` is
gitignored-friendly (use `-derivedDataPath .build`).

## Git workflow
- `main` is the single source of truth. Branch off it; **push to `main`** (the owner
  works this way deliberately).
- After pushing, the GitHub Actions TestFlight workflow runs (see CI below).
- Public repo: `github.com/andmontano-prog/M-lkky-App`.

## Shipping / CI
- `.github/workflows/testflight.yml` + `fastlane/` auto-build & upload to TestFlight on
  push to `main`. **Pending one-time setup** (API key, signing repo, secrets) — see
  `CI_SETUP.md`. Until those secrets exist, CI runs go red (expected). Manual path:
  Xcode → Product ▸ Archive → Distribute ▸ Upload.

## Working style
- High visual bar — match the existing design language, don't improvise UI.
- Keep it local/offline; no networking, no accounts.
- Use `POLISH.md` as the running task/polish tracker; check items off as shipped.
