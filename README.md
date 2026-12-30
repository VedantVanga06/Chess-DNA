# Chess DNA

**Know your game. Master your game.**

A privacy-friendly, local-first chess improvement platform combining advanced game analytics, local Stockfish 18 engine review with persistent bulk analysis queuing, 3,600 validated offline CC0 Lichess tactical puzzles, 3,870 CC0 ECO openings, interactive lessons, and explainable coaching.

This repository contains:
- **`mobile/`** — The **Chess DNA** Android-first Flutter application (`0.2.0`, GPL-3.0-or-later).
- **Root directory (`index.html`, `app.js`, `core.js`, `style.css`)** — The preserved original lightweight JavaScript web MVP.

---

## Mobile App (`mobile/`) — V0.2 Features

1. **Today Headquarters:** Current rating & trend, next achievable rating milestone, daily study goal progress, single prominent **Continue Training** CTA, live Daily Puzzle board preview, recent unanalyzed loss review prompt, 7-day rolling activity strip, recent form pills, next lesson, and active bulk-analysis queue status.
2. **Analyze Hub:**
   - **Overview:** Range filters (`All time`, `30d`, `7d`), crisp segmented `WdlBar`, interactive rating progression curve, recent momentum comparison, phase accuracy breakdown (strictly from Stockfish-analyzed games), color/time-control/opponent-strength splits, game length distribution, and clock stats.
   - **DNA Profile:** 8 explainable dimensions with radar chart (strictly scored axes only), strength/priority callouts, confidence badges, plain-English meanings, and direct one-tap drill/lesson actions.
   - **Openings:** 3,870 CC0 Lichess ECO openings (`assets/openings/a–e.tsv`), White/Black splits, low-sample warnings, and reliable-sample study recommendations linking straight to matching games.
   - **Games & Bulk Stockfish Queue:** Searchable/filterable game list, multi-select mode, and a persistent SQLite-backed foreground **Bulk Analysis Queue** (latest 5/10/25, recent losses, or custom selection; Quick/Standard/Deep; loss prioritization; pause/resume/cancel; measured ETA; battery-saver tuning; and real Android `BatteryManager` charging-only checks).
3. **Interactive Game Review V0.2:** `chessground` board with crisp coordinates, unmistakable `W`/`B` player bars & live material balance, properly oriented eval bar & interactive graph, legality-verified arrows (strictly preventing stale `posBefore` arrows from rendering on `posAfter`, plus an explicit **Show better move** preview mode), Prev/Next critical error stepper, move-quality summary counts, deterministic verified tactical explanations, expandable Stockfish line, retry position, save as personal puzzle, FEN copy, and PGN export.
4. **Practice (Puzzles):** 3,600 curated, `dartchess`-validated CC0 Lichess puzzles across 16 tactical themes (including 1,100 puzzles under rating 1000) + live Lichess Daily Puzzle (offline fallback), provisional rating calibration (`K=42` while `<10` attempts), session summary dialog, SM-2 spaced repetition, personal mistake puzzles, progressive hints, and solution replay.
5. **Learn:** 6 curriculum levels (18 interactive, legally validated lessons) in a clean roadmap with resume progress badges, focal academy banner, guided moves, quizzes, and follow-up theme drills.
6. **Coach:** Deterministic local coaching engine with exact duration allocation (`5, 10, 15, 20, 30` min guaranteed exact sum), beginner-tier adaptation (`<900` rating prioritizes piece safety, blunder checks, and longer Rapid games), persisted daily check-off tracking, and weekly targets.
7. **Backup, Engine Assets & Settings:** Full local JSON backup & transactional deduplicating restore, optional external NNUE asset downloader for the lightweight APK variant (SHA-256 verified), theme/board/piece customization, edge-to-edge Android layout, Privacy Policy, and GPL-3.0 notices.

## Build & Run

See [`mobile/README.md`](mobile/README.md) for Full Offline vs Lightweight build commands, persistent release signing setup, and test commands.

### Preserved Legacy Web MVP

```sh
python3 -m http.server 8081 --bind 127.0.0.1
npm run check && npm test
```

## Documentation & Legal

- [`docs/PRODUCT_SPEC.md`](docs/PRODUCT_SPEC.md) — Product requirements & positioning
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — System architecture, SQLite schema v2, engine & DNA formulas
- [`docs/DEVELOPMENT_PROGRESS.md`](docs/DEVELOPMENT_PROGRESS.md) — Milestone checklist & verification log
- [`docs/PRIVACY_POLICY.md`](docs/PRIVACY_POLICY.md) — Local-first privacy policy
- [`docs/THIRD_PARTY_NOTICES.md`](docs/THIRD_PARTY_NOTICES.md) — GPL-3.0, CC0, and OFL attribution notices
- [`LICENSE`](LICENSE) — GNU General Public License v3.0 or later
