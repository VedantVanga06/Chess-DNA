# Chess DNA — Product Specification

**Product Name:** Chess DNA  
**Tagline:** *Know your game. Master your game.*  
**Platform:** Android-first mobile application (Flutter & Dart), alongside preserved web MVP.  
**License:** GPL-3.0-or-later (required for `stockfish`, `dartchess`, and `chessground`).

## 1. Mission & Positioning

Chess DNA is a local-first, privacy-respecting personal chess improvement platform designed to help real players improve their Chess.com and Lichess ratings through evidence-based guidance. Rather than presenting generic dashboards or fabricated AI tips, Chess DNA connects real game data, local Stockfish 18 engine evaluations, CC0 Lichess opening & puzzle databases, structured interactive education, and transparent rule-based coaching into one cohesive daily improvement loop.

No account creation, paid subscriptions, backend servers, or paid AI API keys are required.

## 2. Preserved Legacy Web MVP

The original JavaScript web MVP at the repository root (`index.html`, `style.css`, `app.js`, `core.js`, `core.test.js`, `package.json`) remains completely untouched and functional. Existing CI checks (`npm run check && npm test`) continue to pass.

## 3. Core Navigation Architecture

Five primary bottom destinations optimized for one-handed Android ergonomics:

1. **Today** — Personalized daily objective, greeting, streak, daily puzzle, continue last lesson/review, recent form snapshot, recommended next action, improvement priority, and quick game access. Delivers full value even before games are imported.
2. **Analyze** — Import Chess.com/Lichess accounts (incremental sync, configurable range/filters, large history support), PGN/JSON/NDJSON archive import, full descriptive statistics, rating history curves, time-control & color splits, opening intelligence (ECO via CC0 Lichess openings), game list with local Stockfish review, and evidence-based Chess DNA player profile.
3. **Practice** — Daily puzzle (online Lichess API + offline fallback), quick tactical session, theme-based practice (15+ motifs), difficulty tiers (Beginner/Intermediate/Advanced), adaptive skill rating (Elo-style tracking), spaced repetition mistake revision, personal puzzles generated from Stockfish-flagged game blunders, downloadable/refreshable puzzle packs, history & accuracy trends.
4. **Learn** — Six structured levels (Foundations, Opening Principles, Tactical Skills, Middlegame Strategy, Endgames, Practical Improvement) with validated interactive chessboard examples, guided legal move sequences, practice positions, knowledge checks, and completion tracking.
5. **Coach** — Transparent, offline-capable evidence-based coaching engine synthesizing imported games, Stockfish analysis, puzzle accuracy, lesson completion, recurring error motifs, rating band, daily time budget (5/10/15/20/30 min), and user goals into daily and weekly training plans. Every recommendation explains *why* it was chosen.

Secondary surfaces (accessible cleanly from the top bar without crowding primary navigation):
- Player Profile & Connected Accounts
- Progress & Activity Calendar (heatmap, goals, achievements)
- Offline Content & Data Management (export, delete, puzzle pack updates)
- Settings (theme light/dark/system, board theme, piece set, sound/haptics, daily duration, reminders preference)
- Privacy Policy, GPL-3.0 Notice, & Third-Party Attributions

## 4. Analytical Integrity & Transparency Principles

- **Never fabricate scores or evidence.** Chess DNA dimensions show `"Insufficient data"` until minimum sample thresholds are met, alongside explicit confidence/coverage indicators.
- **No false Chess.com accuracy claims.** Our move accuracy formula uses a documented exponential win-probability/centipawn-loss model inspired by open chess literature (based on Lichess's published win% curve) and explicitly labels its formula, limits, and game coverage.
- **Sample sizes & uncertainty matter.** Opening tables warn when sample sizes are low and never equate win rate alone with theoretical opening quality.
- **Heuristic vs. verified engine findings.** Game review clearly differentiates verified Stockfish PV/eval deltas from heuristic strategic/opening labels.
- **Respectful API access.** Timeouts, exponential backoff, cancellation tokens, pagination/incremental sync, and clear user-friendly errors (no hidden 150-game silent caps in the mobile app).
- **Local-first privacy.** Passwords and tokens are never requested; only public usernames/exports are fetched. All games, analyses, puzzles, and progress live in local SQLite.

## 5. Design System ("Warm Ivory Scorebook" / "Midnight Study")

- **Palette:** Deep forest green (`#1B4332` light / `#5BA882` dark), warm ivory (`#F6F3EC` light / `#121614` dark), parchment/pine surfaces, charcoal ink, antique brass accent (`#B07D2B` / `#D4A44C`), restrained semantic evaluation tones.
- **Typography:** Newsreader (editorial serif headings, OFL), Plus Jakarta Sans (clean UI & tabular numerals, OFL), JetBrains Mono (FEN/notation, OFL) — all bundled offline.
- **Brand Mark:** Geometric rook-crown fused with a subtle double-helix DNA motif rendered crisply in vector/PNG for app icon and splash screen.
- **Accessibility:** Minimum 48dp touch targets, WCAG AA+ contrast across both themes, responsive 320–430dp layouts, full font scaling resilience, semantic labels on chessboards and controls.

## 6. Key Data & Licensing Decisions

| Component | Source | License | Distribution Strategy |
| --- | --- | --- | --- |
| Chess rules, SAN/FEN/PGN | `dartchess` (`^0.15.1`) | GPL-3.0 | Bundled Dart dependency |
| Chessboard UI & piece sets | `chessground` (`^11.1.2`) | GPL-3.0 | Bundled Flutter dependency |
| Local chess engine | `stockfish` (`^1.8.1`, Stockfish 18) | GPL-3.0 | Dart FFI native Android plugin |
| Opening database (~3,870 lines) | `lichess-org/chess-openings` (`a–e.tsv`) | CC0 Public Domain | Bundled offline in `assets/openings/` |
| Tactical puzzle starter pack | `database.lichess.org/lichess_db_puzzle.csv.zst` | CC0 Public Domain | Curated & `dartchess`-validated JSON pack bundled offline (~750+ puzzles) + live daily/pack refresh |
| Charts | `fl_chart` + custom painters | MIT | Bundled Flutter dependency |
| Bundled fonts | Newsreader, Plus Jakarta Sans, JetBrains Mono | SIL OFL 1.1 | Bundled in `assets/fonts/` with OFL texts |

## 7. Non-Goals (Out of Scope by Design)

- Real-time online game playing or matchmaking servers.
- Paid subscriptions, ad networks, telemetry tracking, or cloud account sign-in.
- Paid LLM/AI APIs (coaching engine interface is cleanly abstracted so optional external providers could plug in later without coupling core flows).
