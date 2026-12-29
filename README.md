# Chess DNA

**Know your game. Master your game.**

A privacy-friendly, local-first chess improvement platform combining advanced game analytics, local Stockfish 18 engine review, CC0 Lichess opening intelligence, 800+ offline tactical puzzles, interactive lessons, and explainable coaching.

This repository contains:
- **`mobile/`** — The **Chess DNA** Android-first Flutter application (GPL-3.0-or-later).
- **Root directory (`index.html`, `app.js`, `core.js`, `style.css`)** — The preserved original lightweight JavaScript web MVP.

---

## Mobile App (`mobile/`) — Features

1. **Today Dashboard:** Personalized greeting, daily objective, training streak, offline/online daily puzzle preview, continue lesson shortcut, recent form snapshot, and quick game access. Works immediately even before importing games.
2. **Analyze Hub:**
   - Public username import for **Chess.com** (incremental archive caching, configurable 150–1,000+ games, rated/casual filters) and **Lichess** (NDJSON streaming with clocks & opening metadata).
   - Offline **PGN / JSON / NDJSON** archive import (up to 25 MB) + clearly labeled fictional demo set.
   - Win/draw/loss stats, color & time-control splits, rating history curves, streaks, opponent-strength breakdown, game-length distribution, clock/time-management stats, and weekly/monthly comparisons.
   - **Opening Intelligence** backed by 3,870 CC0 Lichess ECO openings (`assets/openings/a–e.tsv`) with low-sample warnings.
   - **Chess DNA Player Profile** across 8 explainable dimensions with confidence badges and radar chart (never invents scores without evidence).
3. **Interactive Game Review:** `chessground` board, evaluation bar & interactive graph, best-move arrows, move-by-move contextual explanations, retry critical positions, copy FEN, share PGN, save mistakes as personal puzzles, and local **Stockfish 18** Quick/Standard/Deep analysis.
4. **Practice (Puzzles):** 806 curated, `dartchess`-validated CC0 Lichess starter puzzles across 16 tactical themes + live Lichess Daily Puzzle (with offline cache/fallback), adaptive Elo rating, SM-2 spaced-repetition mistake revision, personal mistake puzzles, progressive hints, and solution replay.
5. **Learn:** 6 structured curriculum levels (18 interactive, legally validated lessons) with guided board moves, knowledge checks, completion tracking, and follow-up theme drills.
6. **Coach:** Deterministic, zero-API-key coaching engine generating 5, 10, 15, 20, or 30-minute daily plans and weekly focuses, explaining *why* every task was selected.
7. **Progress & Settings:** Streaks, 12-week activity heatmap, achievements, light/dark/system themes, board & piece-set customization, report JSON export, data deletion, Privacy Policy, and GPL-3.0 notices.

## Build & Run the Flutter App

Requires Flutter stable (`3.50+` / Dart `3.14+`), Android SDK `35/36`, and NDK `28.2.13676358` (for compiling Stockfish 18 C++).

```sh
cd mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
flutter build appbundle --release
```

## Preserved Legacy Web MVP

Requires Python 3 (or any static server) and Node 20+ for checks:

```sh
python3 -m http.server 8081 --bind 127.0.0.1
npm run check && npm test
```

## Documentation & Legal

- [`docs/PRODUCT_SPEC.md`](docs/PRODUCT_SPEC.md) — Product requirements & positioning
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — System architecture, SQLite schema, engine & DNA formulas
- [`docs/DEVELOPMENT_PROGRESS.md`](docs/DEVELOPMENT_PROGRESS.md) — Milestone checklist & verification log
- [`docs/PRIVACY_POLICY.md`](docs/PRIVACY_POLICY.md) — Local-first privacy policy
- [`docs/THIRD_PARTY_NOTICES.md`](docs/THIRD_PARTY_NOTICES.md) — GPL-3.0, CC0, and OFL attribution notices
- [`LICENSE`](LICENSE) — GNU General Public License v3.0 or later
