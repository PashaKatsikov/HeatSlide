# Heat Slide

A casual volcanic-themed silhouette puzzle game built with Flutter for Android.

Guess the hidden volcanic relic by its silhouette, pick the matching object among
the choices, build streaks, and unlock the full collection of molten artifacts.

## Package

- Bundle id: `com.heatslide.heatslide`
- Display name: `Heat Slide`

## Project structure

- `lib/screens/loading_screen.dart` — adaptive (portrait/landscape) splash with a
  progress bar that only fills to 100% right before launch.
- `lib/screens/menu_screen.dart` — main menu with stats, Privacy Policy and Support.
- `lib/screens/game_screen.dart` — core silhouette-matching gameplay loop.
- `lib/screens/web_screen.dart` — in-app WebView for Privacy Policy / Support pages.
- `assets/` — all art assets (backgrounds, objects, loading/notification screens, icon).

## Building a release

The release keystore (`android/keystore/*.jks`) and `android/key.properties` are
intentionally **not** committed to version control — generate your own or restore
them locally before building a signed release:

```bash
flutter build apk --release
flutter build appbundle --release
```

Without `android/key.properties`, the release build type falls back to the debug
signing config so local builds still work.
