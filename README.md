# Solitaire

An offline Android app of solitaire games, with no ads or accounts: Klondike, Spider, FreeCell, Pyramid, TriPeaks, Golf and Yukon. Each game has its own difficulty settings, stats, rules and guided game. It's built with [Flutter](https://flutter.dev), so the same code also runs in a browser, without sound.

## Working on it

```sh
flutter test
flutter run
flutter build apk --release
flutter build web --no-web-resources-cdn
```

Android only installs an update over the old version if both are signed with the same key. To sign with the release key, create `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Git ignores that file, and the key must never be committed.

The app never keeps the screen on, so the phone's own screen timeout applies. Please keep it that way.

The app icon is drawn in `tool/icon.svg`, and `tool/make_sounds.py` makes the sound effects.

## Adding a game

1. Write a `Solitaire` with the rules and a `GameInfo` that describes it, in `lib/games/`.
2. Add it to the list in `lib/games/all.dart`.

The table, hints, settings, stats and saved games then work without more code, and the tests in `test/` cover the new game automatically.
