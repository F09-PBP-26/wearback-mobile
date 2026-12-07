# WearBack Mobile

Flutter client for WearBack, backed by Django DRF ([F09-PBP-26/wearback](https://github.com/F09-PBP-26/wearback)).

## Quickstart

```bash
flutter pub get
flutter run --dart-define=WEARBACK_API_BASE_URL=https://hudzaifah51-wearback.pws.cs.ui.ac.id
dart format --line-length 120 --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --release
```
