# Chess DNA — Third-Party Notices & License Compliance

Chess DNA is licensed under the **GNU General Public License v3.0 or later (GPL-3.0-or-later)**. The full license text is included at the repository root in [`LICENSE`](../LICENSE). Complete corresponding source code is published at <https://github.com/VedantVanga06/Chess-DNA>.

## GPL-3.0 Dependencies

| Component | Package / Source | License | Role |
| --- | --- | --- | --- |
| Stockfish 18 Chess Engine | `stockfish` (`1.8.1`, vendored in `mobile/third_party/stockfish`) / [Stockfish](https://stockfishchess.org) | GPL-3.0 | Local native Android UCI engine via Dart FFI (modified `android/build.gradle` & `CMakeLists.txt` to remove Gradle 9-removed `jcenter()`, allow ABI filtering, and support optional `NNUE_EMBEDDING_OFF` downloading official NNUE weights from `tests.stockfishchess.org` with SHA-256 verification; full LICENSE and C++ source included) |
| `dartchess` | `dartchess` (`^0.15.1`) / [lichess-org/dartchess](https://github.com/lichess-org/dartchess) | GPL-3.0 | Bitboards, chess rules, FEN/SAN/PGN parsing |
| `chessground` | `chessground` (`^11.1.2`) / [lichess-org/flutter-chessground](https://github.com/lichess-org/flutter-chessground) | GPL-3.0 | Interactive chessboard renderer & bundled piece sets |

## Public Domain (CC0) Datasets

| Dataset | Source | License | Role |
| --- | --- | --- | --- |
| Lichess Chess Openings (`a–e.tsv`, 3,870 lines) | [lichess-org/chess-openings](https://github.com/lichess-org/chess-openings) | CC0 1.0 Public Domain | Offline ECO opening identification |
| Lichess Puzzle Database (3,600 curated starter puzzles) | [database.lichess.org](https://database.lichess.org/) (`lichess_db_puzzle.csv.zst`) | CC0 1.0 Public Domain | Validated offline tactical training pack (all 806 V0.1 IDs preserved) |

## Bundled Fonts (SIL Open Font License 1.1)

License texts are bundled alongside the font files under `mobile/assets/fonts/`:
- **Newsreader** (`Newsreader-OFL.txt`) — Sparingly used editorial serif wordmark & accents
- **Plus Jakarta Sans** (`PlusJakartaSans-OFL.txt`) — Primary modern UI, headings & tabular numeral font
- **JetBrains Mono** (`JetBrainsMono-OFL.txt`) — Monospace chess notation & FEN font

## Permissive Dart / Flutter Packages (MIT / BSD-3-Clause / Apache-2.0)

`crypto`, `flutter_riverpod`, `go_router`, `sqflite`, `sqflite_common_ffi`, `path`, `path_provider`, `http`, `fl_chart`, `file_picker`, `share_plus`, `shared_preferences`, `intl`, `collection`, `url_launcher`, `uuid`, `mocktail`.

Run `flutter pub deps` or view **Settings → Open-Source & GPL-3.0 Notices** inside the app for runtime attributions.

## Analytical Formula Attribution

The move win-probability sigmoid (`50 + 50 * (2 / (1 + exp(-0.00368208 * cp)) - 1)`) and accuracy curve (`103.1668 * exp(-0.04354 * loss) - 3.1669`) follow the openly published formulas documented by Lichess.org. They are independent of and not equivalent to Chess.com's proprietary CAPS metric.
