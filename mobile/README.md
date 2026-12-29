# Chess DNA (Mobile — Flutter)

Android-first personal chess improvement app built with Flutter `3.50`, Dart `3.14`, `dartchess`, `chessground`, `stockfish` (Stockfish 18 C++17, vendored under `third_party/stockfish` with GPL-3.0 license and Gradle 9.5 build fix), Riverpod `3.x`, GoRouter `18.x`, SQLite (`sqflite`), and `fl_chart`.

## Common commands

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter test --update-goldens test/golden_screenshots_test.dart
flutter build apk --debug
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

Note: Release signing in `android/app/build.gradle.kts` currently falls back to the debug keystore for local verification. Configure a real Play Upload keystore outside version control before publishing to Google Play.

See the root [`README.md`](../README.md) and [`docs/`](../docs/) directory for full architecture, product spec, privacy policy, licensing, and progress documentation.
