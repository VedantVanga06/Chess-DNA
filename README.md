# Chess DNA

A privacy-friendly chess analytics dashboard. Import public Chess.com or Lichess games or load a local JSON/NDJSON archive. Inspect win/draw/loss statistics, color and time-control performance, and opening results; export a JSON report.

## Run locally

Requires Python 3 (static server) or any static HTTP host. No npm dependencies or API keys.

```sh
python -m http.server 8081 --bind 127.0.0.1
```

Open http://localhost:8081 and click **Try fictional demo**. To analyze real data, enter your username and select the platform. The Chess.com source uses its latest six monthly archives, stopping once 150 completed standard games are available; Lichess requests up to 150 games. Import supports Chess.com archive JSON or Lichess NDJSON with player metadata.

## Tests

Node 20+ (22 recommended): `npm run check` and `npm test`.

## Structure

- `core.js`: normalization, filtering and descriptive statistics
- `app.js`: API/import UI and report rendering
- `core.test.js`: deterministic unit tests
- `index.html`, `style.css`: accessible responsive interface

## Scope and limitations

This MVP is not a chess engine. Opening outcomes do not establish opening quality, and sample sizes matter. Unknown openings are retained. Standard completed games only; no Stockfish evaluations, blunder detection, or playing-style claims. Live API availability, CORS and rate limits depend on providers; local import and the clearly fictional demo work without external APIs. Imported data stays in the browser; public username requests go directly to Chess.com/Lichess.
