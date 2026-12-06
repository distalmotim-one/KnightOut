# CLAUDE.md — KnightOut

## Game rules summary
- KnightOut is a fast, snappy **6×8** tactical chess variant (6 files a–f × 8 ranks 1–8),
  built in pure Flutter (Impeller renderer, **no Flame engine**).
- **Knights are removed** from the initial setup. Back rank: R B Q K B R; pawns on
  ranks 2 and 7.
- **Whenever a pawn captures an enemy piece it immediately transforms into a Knight.**
- Target: Android only (Google Play 2026 compliance: compileSdk/targetSdk 36,
  minSdk 24, 16 KB page-size alignment, edge-to-edge, predictive back).
- Developed mostly from mobile + GitHub Actions CI.

## Architecture (3-folder rule)
| Folder | Contents | Rule |
| --- | --- | --- |
| `lib/engine/` | Board state, move generation, rules, AI | **Pure Dart. ZERO `package:flutter` / `dart:ui` imports.** Enforced by `test/engine/architecture_test.dart`. |
| `lib/board/` | Board widgets, `CustomPainter` layers, animations, shaders | May import engine; never the reverse. |
| `lib/app/` | Entry app widget, themes, audio, settings, navigation | May import engine and board. |

- Dependency direction: `app → board → engine`. Never import upward.
- `lib/main.dart` stays minimal: bootstrap + `runApp(KnightOutApp())`.
- Tests mirror `lib/` (`lib/engine/x.dart` → `test/engine/x_test.dart`). Engine logic must have unit tests.

## 120 FPS / Impeller guidelines
- Impeller is enabled explicitly in `AndroidManifest.xml`; don't disable it.
- Budget: ≤ 8.3 ms per frame (build + raster). Profile with `flutter run --profile`, never debug.
- Split the board into layered `CustomPainter`s (squares, pieces, highlights, effects), each in a
  `RepaintBoundary`; repaint only the layer that changed. Pass `repaint:` listenables to painters
  instead of calling `setState` for per-frame animation.
- Drive animations with `AnimationController`/`Ticker`; avoid rebuilding the widget tree per frame.
- No allocations in `paint()`: cache `Paint`, `Path`, `TextPainter`, and `Picture`s; use `const` widgets.
- Avoid `saveLayer`, `Opacity`, `ClipRRect` with anti-alias on hot paths; prefer color alpha and `FragmentProgram` shaders
  (precompile at startup; shaders must be Impeller-compatible).
- Keep engine work (AI search) off the UI thread (`Isolate.run`).

## Security
Never commit keystores, `android/key.properties`, `.env*`, `google-services.json`, or Play Console JSON keys (all git-ignored).

## Before finishing ANY task, run and fix until clean (zero warnings)
```bash
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```
CI additionally runs `flutter build apk --debug`. Release bundles are built only via the manual
`release-aab.yml` workflow.
