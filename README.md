# Solitaire

An offline Android app of simple games, with no ads or accounts. It starts with Klondike solitaire, which has difficulty settings, stats and a guided game, and more games are planned. It's built with [Flutter](https://flutter.dev), so the same code also runs in a browser.

## Working on it

```sh
flutter test
flutter run
flutter build apk --release
flutter build web --no-web-resources-cdn
```

Android only installs an update over the old version if both are signed with the same key. To sign with the release key, create `android/key.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`. Git ignores that file, and the key must never be committed.

The app never keeps the screen on, so the phone's own screen timeout applies. Please keep it that way.

The app icon is drawn in `tool/icon.svg`.
