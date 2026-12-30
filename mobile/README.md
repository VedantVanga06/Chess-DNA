# Chess DNA (Mobile — Flutter)

Android-first personal chess improvement app built with Flutter `3.50`, Dart `3.14`, `dartchess`, `chessground`, `stockfish` (Stockfish 18 C++17, vendored under `third_party/stockfish` with GPL-3.0 license and Gradle 9.5 + optional NNUE toggle), Riverpod `3.x`, GoRouter `18.x`, SQLite (`sqflite`, schema v2), `crypto`, and `fl_chart`.

## Build Variants

1. **Full Offline (default):** Stockfish 18 with embedded NNUE weights (`~148 MB` ARM64). Works completely offline on first launch.
   ```sh
   flutter build apk --release --split-per-abi --target-platform android-arm64
   ```
2. **Lightweight (on-demand NNUE download):** Compiles Stockfish 18 with `-DNNUE_EMBEDDING_OFF`. Reduces the base APK dramatically; puzzles, lessons, analytics, and coaching work offline immediately, while Stockfish weights (~107 MB) download on demand from `tests.stockfishchess.org` with SHA-256 verification.
   ```sh
   ORG_GRADLE_PROJECT_stockfishEmbedNnue=false \
     flutter build apk --release --split-per-abi --target-platform android-arm64 \
     --dart-define=EXTERNAL_NNUE=true
   ```
   *(Clear `third_party/stockfish/android/.cxx` when switching between Full and Lightweight builds so CMake reconfigures cleanly.)*

## Persistent Release Signing

`android/app/build.gradle.kts` reads signing credentials from either:
- `mobile/android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) — **gitignored, never commit**, or
- Environment variables (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) — used automatically by `.github/workflows/android-apk.yml` when repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` are configured.

If credentials are absent, Gradle logs a warning and falls back to the debug keystore. **Update note:** Android cannot install a persistent release-signed APK directly over a debug-signed APK; export a full backup from **Settings → Export full local backup (JSON)** first, uninstall the debug-signed app once, install the release-signed APK, and restore your backup. Future builds signed with the same persistent keystore will update cleanly in place.

## Common Commands

```sh
flutter pub get
flutter analyze
flutter test
flutter test --update-goldens test/golden_screenshots_test.dart
flutter build apk --debug
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

See root [`README.md`](../README.md) and [`docs/`](../docs/) for full architecture, product spec, privacy policy, licensing, and progress notes.
