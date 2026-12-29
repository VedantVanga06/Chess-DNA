# Chess DNA — Privacy Policy

**Effective Date:** December 29, 2026  
**Product:** Chess DNA (Android mobile application & preserved web MVP)  
**Source Code:** https://github.com/VedantVanga06/Chess-DNA

Chess DNA is built to be **local-first and privacy-respecting**.

## 1. Data We Do Not Collect
- No accounts, email addresses, or names required.
- No Chess.com passwords, Lichess OAuth tokens, or private credentials.
- No analytics SDKs, advertising IDs, crash-tracking telemetry, or third-party trackers.
- No location, contacts, microphone, camera, or background sensors.

## 2. Permissions Used
- **`INTERNET`** (Android): Used strictly when you tap **Import games** (Chess.com / Lichess public APIs) or **Refresh daily puzzle** (Lichess public daily puzzle endpoint).

## 3. Local Storage
All imported games, Stockfish analysis results, player profiles, puzzle attempts, spaced-repetition intervals, lesson completion, streaks, and preferences are stored exclusively in SQLite and SharedPreferences on your device.

## 4. Third-Party Services Contacted Directly
When initiated by you, the app connects directly from your device over HTTPS to:
- **Chess.com Published-Data API** (`https://api.chess.com/pub/...`) — governed by Chess.com's terms & privacy policy.
- **Lichess Public API** (`https://lichess.org/api/...`) — governed by Lichess's privacy policy.

No Chess DNA backend server proxies, copies, or retains this data.

## 5. Export & Deletion Controls
From **Settings → Data & privacy**, you may export an analytics summary JSON snapshot or permanently delete any connected profile or all local user data at any time. Uninstalling the app also removes all local data stored within the app sandbox.
