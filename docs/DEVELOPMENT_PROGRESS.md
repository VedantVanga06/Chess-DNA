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
