# Sticker Collector Developer Docs

## Project Summary

Sticker Collector is a local-first Flutter sticker maker. The current app can pick or capture a photo, generate a transparent PNG sticker draft, review it, refine the cutout with polygon or brush tools, save local JSON metadata, and show saved stickers on a soft calendar-style dashboard.

The app has no backend by design. Image bytes are stored as local files, and JSON stores paths plus lightweight edit metadata only.

Current status:

- Flutter app compiles for Android debug.
- Local capture/gallery flow is wired through `image_picker`.
- Sticker processing is abstracted behind `StickerProcessor`.
- Transparent PNG generation works for polygon masks.
- Brush erase/restore updates a saved mask bitmap.
- Border rendering follows alpha silhouette through dilation, not a rectangle.
- Thumbnails are PNG files and preserve alpha transparency.
- Dashboard calendar cells use `thumbnailPath`, not `stickerImagePath`.
- Delete removes original, cropped, final, thumb, and mask files.
- JSON metadata survives repository reload.
- Missing dashboard/review image files render broken-image UI instead of crashing.
- Large image processing resizes inputs before mask generation.
- `flutter analyze`, `flutter test`, and Android debug build pass.

Not implemented by design:

- Firebase, auth, backend APIs, remote sync, payments, or social sharing.
- Production ML background removal. `AutoCutoutStickerProcessor` currently uses a local heuristic and falls back gracefully.
- Advanced editor tools such as zoom/pan, undo history, feather previews, or complex color picking.

## Tech Stack

- Flutter, Material 3
- `flutter_riverpod` for dependency injection and async sticker list state
- `go_router` for navigation
- `image_picker` for camera/gallery input
- `image_cropper` remains available for legacy crop flow
- `path_provider` for app documents directory
- `image` for decode, resize, alpha masks, PNG encoding, and pixel tests
- `uuid` for sticker IDs
- `intl` for date labels

Test-only:

- `path_provider_platform_interface` is declared in dev dependencies so tests can fake the app documents directory.

## Folder Map

```text
lib/
  app/
    app.dart
    router.dart
    theme.dart
  core/
    image/
      auto_cutout_sticker_processor.dart
      basic_sticker_processor.dart
      brush_mask_processor.dart
      polygon_mask_processor.dart
      sticker_border_renderer.dart
      sticker_processor.dart
      thumbnail_generator.dart
      transparent_png_utils.dart
    storage/
      local_file_storage.dart
  features/
    capture/presentation/capture_page.dart
    dashboard/presentation/dashboard_page.dart
    manual_crop/presentation/manual_crop_page.dart
    sticker_editor/presentation/sticker_editor_page.dart
    sticker_review/presentation/
      sticker_draft.dart
      sticker_review_page.dart
    stickers/
      data/
        local_sticker_repository.dart
        sticker_entry.dart
        sticker_repository.dart
      providers/sticker_providers.dart
test/
  sticker_pipeline_test.dart
```

## Routes

- `/`: dashboard with month title, calendar sticker grid, add CTA, summary card, recent card, and floating bottom nav pill.
- `/capture`: pick image from camera/gallery, save original, process draft, route to review.
- `/review`: add-sticker form with preview, date row, optional name, style controls, save, edit cutout, and retake.
- `/editor`: polygon and brush cutout editor.
- `/manual-crop`: legacy native crop route, still wired for compatibility.

If a route that requires a `StickerDraft` is opened without one, the router shows a fallback page with a return-to-dashboard action.

## Local File Layout

Resolved from `getApplicationDocumentsDirectory()`:

```text
app_documents/
  stickers/
    stickers.json
    original/{id}.jpg
    cropped/{id}.jpg
    final/{id}.png
    thumb/{id}.png
    mask/{id}.png
```

Notes:

- Final stickers are PNG with alpha transparency.
- Thumbnails are PNG to preserve transparency.
- JSON stores paths, normalized polygon coordinates, timestamps, and small metadata only.
- Dashboard uses `thumbnailPath`; it does not load full-size sticker PNGs in the calendar.

## Data Model

`StickerProcessResult` includes:

- `stickerImagePath`
- `thumbnailPath`
- optional `maskImagePath`
- optional normalized `polygonPoints`
- `originalWidth` and `originalHeight`
- `usedAutoCutout`
- optional `processingNote`

`StickerStyle` includes:

- `borderEnabled`
- `borderColorArgb`
- `borderWidth`
- `edgeFeather`
- `trimTransparentPadding`

`StickerPoint` stores normalized coordinates:

- `xNormalized`
- `yNormalized`

`StickerEntry` persists:

- original, cropped, final, thumbnail, and mask file paths
- optional polygon points
- auto-cutout status and processing note
- optional title
- created/updated timestamps

## Processing Pipeline

`StickerProcessor` remains the top-level abstraction:

```dart
abstract class StickerProcessor {
  Future<StickerProcessResult> process({
    required String inputImagePath,
    StickerStyle style = const StickerStyle(),
  });
}
```

Current implementations and helpers:

- `AutoCutoutStickerProcessor`: local edge/color foreground heuristic, writes mask/final/thumb when confidence is usable, otherwise falls back to `BasicStickerProcessor`.
- `BasicStickerProcessor`: rectangular PNG fallback with safe resize and light color adjustment.
- `PolygonMaskProcessor`: rasterizes normalized polygon points to a mask, applies alpha, optional border, trim, final PNG, and thumbnail.
- `BrushMaskProcessor`: starts from an existing mask or full mask, applies erase/restore brush strokes, then writes mask/final/thumb.
- `StickerBorderRenderer`: expands alpha by radius and composites border color behind non-transparent source pixels.
- `TransparentPngUtils`: decode, resize, apply mask, trim transparent padding, write PNG.
- `ThumbnailGenerator`: resizes to 300px and writes PNG.

Important hardening fix:

- Border rendering now explicitly initializes its output transparent and only overlays non-transparent source pixels. This prevents transparent source pixels from erasing the generated silhouette border.

## Editor Notes

`StickerEditorPage` has two modes:

- Polygon: drag points, add point near an edge, delete selected point, reset outline, preview/save.
- Brush: erase/restore strokes with brush size slider.

Coordinates are normalized against the displayed image rectangle, not the surrounding card. This avoids saving points from a cropped `BoxFit.cover` coordinate space.

Known editor limitations:

- Brush strokes are minimal and destructive at save time; there is no undo stack.
- The brush UI paints stroke overlays but does not show a fully composited live alpha preview before save.
- Polygon editing has basic point selection and insertion, but no zoom/pan or curve smoothing.
- `edgeFeather` is modeled but not meaningfully implemented yet.

## Repository Behavior

`LocalStickerRepository`:

- Reads/writes `stickers.json`.
- Sorts `getAll()` newest first.
- Inserts or replaces by ID on save.
- Returns an empty list for missing, empty, invalid, or unreadable JSON.
- Deletes metadata plus all associated files:
  - original
  - cropped
  - final
  - thumbnail
  - mask

## Error Handling

Current behavior:

- Camera/gallery cancel does not create a draft.
- Crop cancel returns to review.
- Processing/save/delete/crop failures show SnackBars.
- Dashboard and review image widgets check file existence and show broken-image UI when files are missing.
- Repository tolerates invalid JSON by returning an empty list.
- Processing resizes large inputs to reduce memory pressure.

Weak spots:

- Auto cutout is heuristic, not production ML.
- There is no cleanup for abandoned unsaved drafts.
- Missing files in saved metadata are tolerated visually, but there is no automatic metadata repair.
- Very large images are resized before processing, but processing still runs synchronously on the main isolate.

## Tests Added

`test/sticker_pipeline_test.dart` verifies:

- Polygon mask output has opaque pixels inside the polygon and transparent pixels outside it.
- Border renderer follows alpha silhouette and does not draw a rectangle.
- Brush erase and restore change the saved mask bitmap.
- Thumbnail generation writes PNG and preserves alpha transparency.
- JSON metadata survives repository reload.
- Delete removes original, cropped, final, thumb, and mask files.
- Large polygon-processing inputs are resized before output generation.

## Verified Commands

These commands were run from `/home/sabbir/Documents/sticker`:

```bash
/home/sabbir/flutter/bin/flutter pub get
/home/sabbir/flutter/bin/dart format lib test
/home/sabbir/flutter/bin/flutter test
/home/sabbir/flutter/bin/flutter analyze
/home/sabbir/flutter/bin/flutter build apk --debug
```

The Android debug APK is generated at:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

## Android Release Signing

Release signing is configured through a local, ignored properties file. Do not commit signing secrets.

- Keystore path: `/home/sabbir/sticker-upload-keystore.jks`
- Key alias: `sticker_upload`
- Properties file: `android/key.properties`
- Ignored secrets: `android/key.properties`, `*.jks`, `*.keystore`

`android/key.properties` must contain the real passwords before release builds:

```properties
storePassword=...
keyPassword=...
keyAlias=sticker_upload
storeFile=/home/sabbir/sticker-upload-keystore.jks
```

Build debug APK:

```bash
/home/sabbir/flutter/bin/flutter build apk --debug
```

Build universal release APK:

```bash
/home/sabbir/flutter/bin/flutter build apk --release
```

Build split-per-ABI release APKs:

```bash
/home/sabbir/flutter/bin/flutter build apk --release --split-per-abi
```

Build Play Store app bundle:

```bash
/home/sabbir/flutter/bin/flutter build appbundle --release
```

For direct install on most modern Android phones, use:

```text
build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

## How To Run

Analyze:

```bash
/home/sabbir/flutter/bin/flutter analyze
```

Run tests:

```bash
/home/sabbir/flutter/bin/flutter test
```

Build Android debug:

```bash
/home/sabbir/flutter/bin/flutter build apk --debug
```

Run the app:

```bash
/home/sabbir/flutter/bin/flutter run
```
