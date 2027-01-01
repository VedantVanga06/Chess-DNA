# Chess DNA — Development Progress

**Active Branch:** `feature/chess-dna-mobile`  
**Base Commit:** `56d9834` (`Publish tested Chess DNA MVP` on `main`)  
**Started:** 2026-12-29 UTC  

## Environment Summary

- Flutter `3.50.0` (stable), Dart `3.14.0`
- Android SDK `36` / build-tools `35.0.0`, OpenJDK `21.0.13`
- Google Chrome `158` (available for web preview / checks)
- Android NDK: not preinstalled (will check if `stockfish` plugin requires it via `sdkmanager`)
- Preserved legacy web MVP verified: `npm run check && npm test` passed (5/5 tests)

## Milestone Checklist

### Milestone 1 — Audit, Architecture, Design System, Branding, Navigation, Foundation
- [x] Complete repository audit & git history check
- [x] Verify preserved web MVP tests (`5/5` pass)
- [x] Create `feature/chess-dna-mobile` branch
- [x] Download CC0 Lichess opening database (`a–e.tsv`, 3,870 lines, 400K)
- [x] Write `docs/PRODUCT_SPEC.md`, `docs/ARCHITECTURE.md`, `docs/DEVELOPMENT_PROGRESS.md`
- [x] Download bundled OFL fonts (`Newsreader`, `Plus Jakarta Sans`, `JetBrains Mono`)
- [x] Add Flutter dependencies & install Android NDK `28.2.13676358` + CMake `3.22.1`
- [x] Implement design system (`Warm Ivory Scorebook` light / `Midnight Study` dark), brand mark, launcher icons, splash screen
- [x] Implement SQLite database schema v1 & migrations + Riverpod 3.x provider graph + GoRouter 5-tab shell

### Milestone 2 — Game Import, Persistence, Statistical Analytics, Opening Intelligence, Rating History
- [x] Chess.com API client (incremental sync, archives, date ranges, backoff, caching)
- [x] Lichess API client (NDJSON streaming, clocks, provider evals, rated/casual/speed filters)
- [x] PGN / Chess.com JSON / Lichess NDJSON archive import with safe size limits & duplicate detection (fixed `?` Site header dedupe bug)
- [x] CC0 ECO opening classifier (`dartchess` move playback & longest-prefix matching)
- [x] Comprehensive statistical engine (color, speed, rating history, streaks, opponent strength, game length, time management, weekly/monthly comparison)
- [x] Analyze overview, Import hub, Games list, Rating History & Opening Intelligence screens

### Milestone 3 — Stockfish Integration, Game Review, & Chess DNA Player Profile
- [x] `EngineService` abstraction + `StockfishService` (Stockfish 18 FFI, Quick/Standard/Deep, cancelable, crash-safe)
- [x] UCI output parser, win% & accuracy formula, classification, phase segmentation, contextual explanations
- [x] Interactive Game Review screen (chessground board, eval bar, eval graph, arrows, retry, export PGN/FEN, create personal puzzle)
- [x] Explainable 8-dimension Chess DNA Player Profile with radar visualization (strictly scored axes only) & confidence badges

### Milestone 4 — Puzzle Engine, Curated CC0 Datasets, Adaptive Training & Personal Puzzles
- [x] Curated, `dartchess`-validated CC0 Lichess puzzle starter pack (806 puzzles across 16+ themes & all rating bands)
- [x] Daily puzzle (Lichess live API + offline cache/fallback)
- [x] Interactive puzzle solver (`chessground`, tap/drag, legal moves, auto opponent response, promotion, progressive hints, solution replay)
- [x] Adaptive skill rating, theme filters, difficulty tiers, SM-2 spaced repetition mistake revision, personal blunder puzzles, accuracy trends

### Milestone 5 — Interactive Learning Curriculum
- [x] 6 levels (Foundations, Opening Principles, Tactical Skills, Middlegame Strategy, Endgames, Practical Improvement)
- [x] 18 validated lessons with interactive chessboard steps, guided moves, quizzes, completion tracking
- [x] Unit test verifying every single authored lesson FEN, expected move, and quiz answer

### Milestone 6 — Personalized Coaching, Today Dashboard, Progress & Settings
- [x] Deterministic evidence-based `RuleBasedCoachEngine` behind `CoachingProvider` (5/10/15/20/30 min plans, clear rationale, works with zero games)
- [x] Today dashboard (greeting, daily objective, streak, daily puzzle, resume card, form, priority action)
- [x] Progress & 12-week activity heatmap, goals, achievements
- [x] Settings, profile/accounts, daily puzzle refresh, export/delete data, Privacy Policy, GPL-3.0 & Third-Party Notices

### Milestone 7 — Testing, Builds, Visual Inspection & Final Refinement
- [x] Comprehensive unit, DB, content validation, widget, and golden screenshot tests across 320–430dp in light & dark themes (17 PNGs)
- [x] Inspected rendered screenshots with `view_file` and completed visual polish pass (Material ripple wrapper, hoisted theme counts provider, TabBar clipping, chart padding, scored-only DNA radar, clean book move notation, 320dp AppBar fit, `"Personal game puzzles"` title trim)
- [x] `dart format` & `flutter analyze` (`No issues found!`) & `flutter test` (17/17 passing across content validation, domain/DB unit tests, golden tests, and 5-tab navigation smoke test)
- [x] Preserved legacy web MVP verified (`npm run check && npm test`: 5/5 passing)
- [x] Vendored `stockfish-1.8.1` (GPL-3.0) under `mobile/third_party/stockfish/` and removed Gradle 9-removed `jcenter()` / legacy AGP 3.5 block
- [x] Android debug APK, universal release APK, split-per-ABI release APKs, and Play Store App Bundle built cleanly
- [x] Measured APK/AAB sizes & verified `libstockfish.so` compiled for `arm64-v8a`, `armeabi-v7a`, and `x86_64`

## Measured Android Build Artifacts

| Artifact | Size (Decimal / Binary) | Notes |
| --- | --- | --- |
| `app-arm64-v8a-release.apk` | `148.6 MB` (`142 MiB`) | Real download/install size for modern ARM64 phones |
| `app-armeabi-v7a-release.apk` | `146.1 MB` (`140 MiB`) | Legacy 32-bit ARM release APK |
| `app-x86_64-release.apk` | `150.0 MB` (`144 MiB`) | Emulator / x86_64 release APK |
| `app-release.apk` (universal) | `414.2 MB` (`396 MiB`) | Contains all 3 ABIs; debug-signed for local testing |
| `app-release.aab` (App Bundle) | `531.0 MB` (`507 MiB`) | Play Store serves single-ABI slices (~145 MB) |
| `app-debug.apk` (universal) | `514 MiB` | Verified `libstockfish.so` (~115 MB/ABI w/ embedded NNUE) |

Icon font tree-shaking reduced `MaterialIcons-Regular.otf` by **99.4%** (`1,645,184 B` → `10,692 B`) and `CupertinoIcons.ttf` by **99.7%**.

## Known Limitations & Honest Notes

- **No interactive Android emulator / device attached:** Visual verification was executed via exact Flutter golden test PNG renders (`mobile/test/goldens/*.png`) across `320×640`, `360×800`, `390×844`, and `430×932` viewports in light and dark themes. Real-device testing on physical Android hardware is still required for live Stockfish 18 thermal profiling, cold-start latency measurements, haptics, and file-picker UX.
- **APK/AAB size dominated by Stockfish 18 dual NNUE:** Each ABI's `libstockfish.so` is ~115 MB due to embedded NNUE neural network weights. Future optimization: host optional NNUE weights via Play Asset Delivery or user-initiated download so base install shrinks to ~30–35 MB.
- **Release signing:** `mobile/android/app/build.gradle.kts` currently falls back to the debug signing key so `--release` builds succeed locally without committing secrets. Configure an external Play Upload keystore before Play Store submission.
- **Shared VM Maven Central 429:** During this build, `repo.maven.apache.org` returned HTTP 429 to the build VM IP. Google's official Maven Central GCS mirror (`https://maven-central.storage-download.googleapis.com/maven2/`) was added ahead of `mavenCentral()` in `mobile/android/settings.gradle.kts` and `mobile/android/build.gradle.kts` (and a local `~/.gradle/init.d/maven-gcs-mirror.gradle` handled Flutter's nested `:gradle` included build).
- **Audio synthesis & local OS reminders:** Sound toggle and local reminder time preference persist in `SharedPreferences`; bundled audio files (`audioplayers`) and scheduled OS notification delivery (`flutter_local_notifications`) are clean future additions.
- **Public dataset packs:** Starter pack includes 806 validated CC0 Lichess puzzles offline; "Refresh daily puzzle cache" fetches Lichess's daily puzzle live. Multi-pack zip downloads from a static CDN can be added later.

## Play Store Publication Next Steps

1. Generate an upload keystore outside git and wire `key.properties` signing in `mobile/android/app/build.gradle.kts`.
2. Smoke-test `app-arm64-v8a-release.apk` on a physical Android device (import real Chess.com/Lichess accounts, run Stockfish Quick/Standard/Deep analysis, verify thermals and cancellation, test file picker, share sheet, and dark mode).
3. Review/host `docs/PRIVACY_POLICY.md` at a public URL and verify GPL-3.0 source availability link (`https://github.com/VedantVanga06/Chess-DNA`).
4. Optionally add Play Asset Delivery / on-demand NNUE download to reduce base APK size under 40 MB.
5. Prepare Play Store graphics, store listing, and upload `app-release.aab` to Internal Testing track.

---

## Chess DNA V0.2 — Premium Experience, Analysis Accuracy & Performance (`feature/chess-dna-v0.2-premium`)

**Base Commit:** `3a268d4720c7bc14891f851117dc4c2f3add0c24` (`feature/chess-dna-mobile`)  
**Version:** `0.2.0+2`

### Completed V0.2 Upgrades
- [x] **Modern UI/UX Redesign:** Shifted all headings/UI to `Plus Jakarta Sans` (tabular numerals), reserving `Newsreader` serif sparingly for brand moments. Replaced repetitive boxed cards with open-canvas hairline `DnaListGroup` rows, tightened spacing, refined Alabaster & Forest / Obsidian Pine palettes, enabled Android edge-to-edge system bars, and replaced `WdlBar` with a bulletproof `CustomPaint` bar.
- [x] **Today Headquarters:** Added current rating & delta, next achievable rating milestone bar, single focal Continue Training CTA, live Daily Puzzle preview, review-needed loss shortcut, 7-day rolling activity strip, recent form pills, active bulk-analysis status banner, and open-canvas next lesson/recent game rows.
- [x] **Critical Chess Correctness Fixes:**
  - Fixed Game Review stale-arrow sync bug (`posBefore`'s `bestUci` was previously overlaid onto `posAfter`); every arrow is now legality-validated via `parseLegalUci(displayedPos, uci)` plus an explicit **Show better move** alternative-position preview.
  - Fixed eval bar label flipping under Black orientation and unanalyzed horizontal `—` badge.
  - Fixed checkmate `mate == 0` polarity (`1.0` / `1-0` for White mate, `0.0` / `0-1` for Black mate) in `EvalMath`, `GameAnalysisRunner`, `EvalGraph`, and `GameReviewScreen`.
  - Fixed `EvalGraph` touch-picking index alignment and missed forced-mate classification.
  - Prevented false `"Stockfish's top move"` claims when `playedUci != bestUci`, and added deterministic `dartchess`-verified hanging-piece & missed-free-capture explanations.
- [x] **Game Review V0.2:** Added unmistakable `W`/`B` player bars with live material advantage, Prev/Next critical error stepper, move-quality summary pills, expandable Stockfish line, and paired move table.
- [x] **Persistent Bulk Stockfish Analysis Queue:** Added SQLite schema v2 (`analysis_queue` table w/ safe `v1 → v2` migration), latest 5/10/25/losses/custom multi-select, Quick/Standard/Deep presets, loss prioritization, pause/resume/cancel, measured ETA, battery-saver 1-thread/cool-down tuning, real Android `BatteryManager` charging-only check (`MethodChannel`), and auto-pause on app background.
- [x] **Analyze & DNA Upgrades:** Added `All/30d/7d` range filters, Stockfish-only phase accuracy breakdown, searchable/filterable Games tab w/ multi-select, reliable-sample opening callouts, plain-English DNA meanings, and direct one-tap drill/lesson actions.
- [x] **Coach V0.2:** Guaranteed exact task duration sums across all budgets (`5/10/15/20/30` — e.g. `15m = 6+5+4`, fixing the prior `7+4+5=16` bug), beginner-tier adaptation (`<900` rating prioritizes piece safety, blunder checks, and longer Rapid time controls), single-row time selector, non-clipping 2×2 goals, and SQLite-persisted daily task check-offs (`coach_task_completions`).
- [x] **Practice & Learn V0.2:** Expanded curated CC0 Lichess offline pack from **806 to 3,600** `dartchess`-validated puzzles (1,100 under rating 1000, preserving all 806 V0.1 IDs), provisional rating calibration (`K=42` while `<10` attempts), session summary dialog, and open-canvas Learn roadmap with resume badges.
- [x] **APK Size Optimization & Release Signing:** Added optional `stockfishEmbedNnue` Gradle/CMake flag (`-DNNUE_EMBEDDING_OFF`) paired with `EngineAssetManager` (streaming download + SHA-256 verification + offline status for official Stockfish 18 NNUE files), wired persistent release signing (`key.properties` / CI secrets), and added full local JSON backup & deduplicating restore (`BackupService`).
- [x] **Verification:** `flutter analyze` (`No issues found!`), `npm run check && npm test` (`5/5`), `content_validation_test.dart` (3,600 puzzles + 3,870 openings + 18 lessons), `domain_unit_test.dart` (`15/15`), `v02_regression_test.dart` (`10/10`), and `golden_screenshots_test.dart` (20 PNGs across light/dark/empty/320dp + 5-tab 360dp smoke test).
- [x] **CI Dual-APK Delivery:** Updated `.github/workflows/android-apk.yml` to run all tests and build + verify + upload **both** `chess-dna-arm64-release-full-offline-apk` and `chess-dna-arm64-release-lightweight-apk`.

---

## Chess DNA V0.2.1 — Polish, Correctness, Personalized Daily Puzzles & Persistent Signing (`feature/chess-dna-v0.2.1-polish`)

**Base Commit:** `21c795e52da2919317f695c39d5dc79cf123ae2d` (`feature/chess-dna-v0.2-premium`)  
**Version:** `0.2.1+3`

### Completed V0.2.1 Improvements
- [x] **Miniature Chessboard Coordinates Fix:** Set `coordinates: false` on `AppBoardTheme.forest.background` and `orientation: Side.black` on `blackCoordBackground` in `mobile/lib/core/theme/board_themes.dart` so `StaticChessboard` previews never render overlapping coordinate labels and Black-oriented boards show correct rank/file labels.
- [x] **Coach Null-Rating & Empty-State Fixes:** Eliminated `At ~null` when `currentPlayerRating` is absent, fixed zero-game recommendations (no longer suggests reviewing 5 losses or shows `0 game(s)`), improved pluralization, and added camelCase-to-title fallback for theme labels.
- [x] **Copy & UX Polish:** Replaced technical and awkward strings across Coach, Practice, Settings, Bulk Analysis, Import, Today, and Engine Asset Manager.
- [x] **Personalized Daily Puzzles:** Added `PuzzleRepository.getPersonalizedDailyPuzzle` and `personalizedDailyPuzzleProvider`, wired Today's preview card to `/practice/solve?mode=personalized_daily` so preview and solver always match, and kept Lichess daily puzzle available in Practice.
- [x] **Activity Calendar Upgrade:** Aligned 12-week grid to real Monday–Sunday weeks, added unique month headers, weekday axis labels, `Less → More` intensity legend, `DayActivitySummary` aggregation, and tappable daily detail breakdown.
- [x] **Compact Empty States:** Replaced tall centered empty state in `AnalyzeScreen` and `TodayScreen` with compact top-aligned cards.
- [x] **External Stockfish NNUE Verification & Guard:** Confirmed official Stockfish 18 NNUE URLs redirect to HTTP 200 with exact matching byte sizes (`3,519,630` and `108,919,594`) and SHA-256 digests. Added `Accept-Encoding: identity` and `EngineAssetManager.verifyInstalled()` before Stockfish loads external files to prevent native `exit(EXIT_FAILURE)` crashes on corrupted files.
- [x] **Backup/Restore & Achievement Hardening:** Made `BackupService.restoreBackupJson` idempotent across repeated restores (`puzzle_attempts`, `training_logs`, `rating_snapshots`), backed up `coach_task_completions` and additional settings, and unlocked achievements on bulk analysis completion.
- [x] **Persistent Secure Release Signing:** Generated a dedicated PKCS12 release keystore outside git, stored credentials solely in GitHub Actions repository secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`), added `apksigner` SHA-256 certificate verification + temp keystore cleanup to `.github/workflows/android-apk.yml`.
- [x] **Public Signing Cert SHA-256:** `53:C5:08:0C:04:B0:17:61:28:CC:BD:C0:42:64:37:8E:03:D6:3D:AE:1E:58:0B:C6:E9:6B:A2:61:2B:CD:87:18`
