# Sticker Collector

Sticker Collector is a lightweight Flutter MVP for a local-first sticker creation loop.

The app currently lets a user:

- take a photo or pick one from the gallery
- generate a simple sticker-style processed image locally
- review the result
- manually crop and regenerate the preview
- save the final sticker metadata and files locally
- view saved stickers in a dashboard grid
- delete saved stickers and their associated local files

There is no backend, auth, Firebase, social sharing, subscription system, onboarding, calendar, stats, or remote sync in this MVP.

## Developer Docs

Read [DEVELOPER_DOCS.md](DEVELOPER_DOCS.md) for the full project map, route behavior, dependency notes, data model, local file layout, current status, and next-step guidance for future developers or LLM agents.

## Local Commands

Flutter is available on this machine at:

```bash
/home/sabbir/flutter/bin/flutter
```

Common commands:

```bash
/home/sabbir/flutter/bin/flutter pub get
/home/sabbir/flutter/bin/flutter analyze
/home/sabbir/flutter/bin/flutter run
/home/sabbir/flutter/bin/flutter build apk --debug
```

Last verified state:

- `flutter analyze`: passing
- `flutter build apk --debug`: passing
