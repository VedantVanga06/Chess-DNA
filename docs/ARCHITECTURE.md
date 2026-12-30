# Chess DNA — Architecture Document

## 1. Repository Layout

```text
Chess-DNA/
├── index.html, style.css, app.js, core.js, core.test.js, package.json  # Preserved web MVP
├── .github/workflows/ci.yml                                            # Existing Node checks (+ optional Flutter CI notes)
├── LICENSE                                                             # GPL-3.0-or-later license
├── docs/
│   ├── PRODUCT_SPEC.md
│   ├── ARCHITECTURE.md
│   ├── DEVELOPMENT_PROGRESS.md
│   ├── PRIVACY_POLICY.md
│   └── THIRD_PARTY_NOTICES.md
└── mobile/                                                             # Flutter Android-first application
    ├── android/                                                        # Android project, Gradle, manifest, icons, splash
    ├── assets/
    │   ├── openings/          # CC0 Lichess chess-openings (a–e.tsv)
    │   ├── puzzles/           # Curated & validated CC0 Lichess starter pack (JSON)
    │   └── fonts/             # Bundled OFL fonts (Newsreader, Plus Jakarta Sans, JetBrains Mono)
    ├── lib/
    │   ├── main.dart
    │   ├── app.dart           # ProviderScope, theme, GoRouter
    │   ├── core/
    │   │   ├── theme/         # Design tokens, color schemes, typography, brand mark
    │   │   ├── routing/       # GoRouter StatefulShellRoute (5 tabs + secondary routes)
    │   │   ├── db/            # SQLite AppDatabase, schema v1, migrations, seeders
    │   │   ├── chess/         # dartchess helpers, PGN/SAN/FEN, ECO classifier, accuracy & eval math
    │   │   ├── engine/        # EngineService interface, StockfishService, UCI parser, analysis runner
    │   │   ├── network/       # Respectful HTTP client (timeouts, backoff, cancellation)
    │   │   ├── widgets/       # Shared editorial UI components, empty/error/loading states, board wrapper
    │   │   └── utils/         # Formatters, result/error types, haptics/sound helper
    │   └── features/
    │       ├── onboarding/    # Lightweight first-run setup (skip anytime, no account required)
    │       ├── today/         # Daily dashboard, objective, streak, daily puzzle, resume card
    │       ├── analyze/       # Import hub, games list, stats overview, rating history, openings, DNA profile
    │       ├── review/        # Interactive game review, eval bar/graph, best-move arrows, retry, puzzle gen
    │       ├── practice/      # Daily puzzle, quick/theme/adaptive training, spaced repetition, personal puzzles
    │       ├── learn/         # 6-level curriculum, validated interactive lessons, quizzes, completion
    │       ├── coach/         # Evidence-based coaching engine, daily/weekly plans, priority weaknesses
    │       ├── progress/      # Activity calendar heatmap, goals, achievements, training log
    │       ├── profile/       # Connected profiles, account sync
    │       └── settings/      # Theme, board, pieces, duration, offline packs, export/delete, privacy, licenses
    └── test/                  # Unit, database, widget, and golden screenshot tests
```

## 2. Layered Data & State Flow

```mermaid
flowchart TD
    UI["Feature Screens & Widgets (ConsumerWidget)"] --> State["Riverpod Providers & Notifiers"]
    State --> Domain["Pure Domain Services (Analytics, OpeningClassifier, DNA Engine, CoachEngine, PuzzleValidator)"]
    State --> Repos["Repositories (Games, Analysis, Puzzles, Learn, Progress, Settings)"]
    Repos --> DB["Local SQLite (sqflite / sqflite_common_ffi in tests)"]
    Repos --> API["External Clients (Chess.com Pub API, Lichess API, Lichess Daily Puzzle)"]
    Domain --> Chess["dartchess (Bitboards, Legal Moves, FEN, SAN, PGN)"]
    State --> Engine["EngineService (Stockfish 18 via FFI + Cancelable Queue)"]
```

## 3. Database Schema (SQLite v2, backward-compatible migration from v1)

Core tables with explicit foreign keys, indexes, and transactional migrations:

1. `profiles` — Connected player usernames (`id`, `platform`, `username`, `display_name`, `latest_rating`, `last_synced_at`, `created_at`).
2. `games` — Normalized standard chess games (`id`, `profile_id`, `platform`, `external_id`, `white_name`, `black_name`, `white_rating`, `black_rating`, `player_color`, `result`, `termination`, `speed`, `time_control`, `rated`, `played_at`, `ply_count`, `eco`, `opening_name`, `opening_family`, `pgn`, `clocks_json`, `url`, `analysis_depth`, `analysis_mode`, `player_accuracy`, `opponent_accuracy`, `created_at`). Unique index on `(platform, external_id, profile_id)` for duplicate detection.
3. `game_analyses` — Cached Stockfish analysis per game (`game_id`, `ply`, `fen`, `played_uci`, `played_san`, `best_uci`, `best_san`, `eval_cp`, `eval_mate`, `best_eval_cp`, `best_eval_mate`, `win_pct_before`, `win_pct_after`, `win_pct_loss`, `cp_loss`, `classification`, `pv_uci`, `phase`, `clock_seconds`, `depth`). Composite PK `(game_id, ply)`.
4. `puzzles` — Curated, downloaded, daily, and personal mistake puzzles (`id`, `source`, `fen`, `setup_move_uci`, `solution_uci`, `rating`, `themes`, `opening_tags`, `explanation`, `difficulty`, `source_game_id`, `source_ply`, `is_daily`, `daily_date`, `created_at`).
5. `puzzle_progress` — Spaced repetition state (SM-2 style intervals) (`puzzle_id`, `attempts`, `solved_count`, `failed_count`, `last_result`, `last_time_ms`, `ease_factor`, `interval_days`, `next_review_at`, `bookmarked`, `updated_at`).
6. `puzzle_attempts` — Chronological attempt log for trends (`id`, `puzzle_id`, `solved`, `used_hint`, `time_ms`, `rating_before`, `rating_after`, `attempted_at`).
7. `lesson_progress` — Curriculum mastery (`lesson_id`, `status`, `completed_steps`, `total_steps`, `quiz_score`, `quiz_total`, `last_position_index`, `completed_at`, `updated_at`).
8. `training_logs` — Daily activity records for streaks, heatmap, and weekly goals (`id`, `activity_type`, `reference_id`, `duration_seconds`, `metadata_json`, `completed_at`, `day_key`).
9. `coach_plans` — Cached daily/weekly generated coaching plans (`id`, `plan_date`, `duration_minutes`, `goal`, `plan_json`, `created_at`).
10. `rating_snapshots` — Rating points over time (`id`, `profile_id`, `platform`, `speed`, `rating`, `recorded_at`, `game_id`).
11. `sync_checkpoints` — Incremental sync state per profile/archive month (`profile_id`, `archive_key`, `fetched_at`, `game_count`, `is_complete`).
12. `achievements` — Earned milestone badges (`id`, `unlocked_at`).
13. `analysis_queue` *(v2)* — Persistent foreground bulk Stockfish analysis queue (`game_id`, `mode`, `priority`, `status`, `force_reanalyze`, `completed_plies`, `total_plies`, `error_message`, `enqueued_at`, `updated_at`).
14. `coach_task_completions` *(v2)* — Daily checked-off Coach task IDs (`day_key`, `task_id`, `completed_at`).

## 4. Background Execution & Isolates

- **Game parsing, PGN normalization, ECO classification, and heavy statistics** run via `Isolate.run` / `compute` when batch size exceeds thresholds, preventing UI frame drops.
- **Stockfish Engine Lifecycle:** Abstracted behind `EngineService` so tests and headless environments can inject a deterministic fake/mock engine without native FFI requirements. On Android, `StockfishService` manages a single persistent `Stockfish()` instance (respecting the package's singleton rule), queues requests serially with cooperative cancellation tokens, supports Quick (depth 8), Standard (depth 12), and Deep (depth 16) modes, handles `stop` + `isready` handshakes cleanly, persists each game's analysis incrementally into SQLite for crash/process-death recovery, and disposes cleanly on lifecycle teardown.
- **Analysis Accuracy Formula:** Win probability conversion follows the widely documented Lichess sigmoid curve:
  `winPct(cp) = 50 + 50 * (2 / (1 + exp(-0.00368208 * cp)) - 1)`
  Move accuracy follows:
  `accuracy(loss) = clamp(103.1668 * exp(-0.04354 * loss) - 3.1669, 0, 100)`
  Game accuracy is a weighted/harmonic mean across player non-book moves (with clear labels noting this is *not* identical to Chess.com's proprietary CAPS metric).
- **Move Classification Thresholds (win% loss from mover's perspective):**
  - `best`: played engine's #1 move or win% loss ≤ 1.5
  - `excellent`: loss ≤ 3.5
  - `good`: loss ≤ 6.0
  - `inaccuracy`: loss > 6.0 and ≤ 12.0
  - `mistake`: loss > 12.0 and ≤ 20.0
  - `blunder`: loss > 20.0 (or drops winning/equal position to forced mate)
  - `missed_win`: player was winning (win% ≥ 70) and dropped ≥ 15 win% without reaching losing

## 5. Chess DNA Profile Methodology

Eight explainable dimensions scored 0–100 *only* when minimum evidence thresholds are met:
1. **Tactical Awareness** (requires ≥ 10 puzzle attempts or ≥ 3 analyzed games) — Combines puzzle solve accuracy, rating-adjusted difficulty, and blunder rate per 100 non-opening moves.
2. **Opening Execution** (requires ≥ 3 analyzed games) — Average win% loss during opening phase (moves 1–12 / ECO book exit + 2 moves).
3. **Middlegame Decision-Making** (requires ≥ 3 analyzed games) — Average win% loss and mistake rate in middlegame phase.
4. **Endgame Technique** (requires ≥ 3 analyzed games reaching endgame) — Average win% loss in endgame phase and conversion rate when entering endgame ahead.
5. **Defensive Awareness** (requires ≥ 3 analyzed games with difficult positions) — Accuracy when evaluating worse (eval < -100 cp) and missed counter-chances.
6. **Consistency** (requires ≥ 5 games) — Inverse volatility of game accuracy / result swings and low abandonment/blunder variance.
7. **Time Management** (requires ≥ 5 games with clock data) — Correlation between clock pressure (<10% remaining) and blunders, plus average time-remaining ratio.
8. **Attacking Effectiveness** (requires ≥ 5 analyzed games with winning chances) — Conversion rate from ≥ +200 cp advantage and checkmate/forcing accuracy.

Each dimension reports `{score?, confidence (low/medium/high), coverageText, formulaSummary, sampleCount}`.

## 6. External API Etiquette

- **Chess.com Published Data API:** Custom descriptive `User-Agent`, archive index fetch + parallel-bounded monthly fetches (newest first), ETag/checkpoint caching so already-completed past months are never re-fetched, configurable game limits (up to 1,000+ or full date range), polite retry/backoff on 429/5xx.
- **Lichess Public API:** NDJSON streaming (`pgnInJson=true&opening=true&clocks=true&evals=true` — note Lichess even provides existing server evals when available, clearly tagged as provider evals vs local Stockfish!), configurable `max` / `since` / `until` / `perfType` / `rated`, cancellation support, backoff on 429.
- **Lichess Daily Puzzle API:** Cached by `YYYY-MM-DD` in SQLite so offline sessions reuse today's or starter puzzles seamlessly.

## 7. Coaching Engine Architecture

`CoachEngine` is a pure deterministic Dart module implementing an abstract `CoachingProvider` interface so optional cloud/LLM explanation adapters can be wired later without modifying UI or database layers. Inputs: `List<GameSummary>`, `PlayerDnaProfile`, `PuzzleStats`, `LessonProgress`, `CoachPreferences` (`durationMinutes`, `goal`, `currentRating`). Outputs: prioritized `CoachPlan` with timed blocks summing cleanly to the chosen 5/10/15/20/30-minute target, each carrying an explicit evidence string (`whyRecommended`).
