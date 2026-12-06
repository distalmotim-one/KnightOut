# CLAUDE.md — KnightOut

## Name and spelling
- The game is **KnightOut**: one word, capital K and capital O. Never "Knightout",
  "Knight Out", "KnightOUT" or "Knight-Out", in code, UI text, docs, commits and
  store copy. (Package/app ids stay lowercase: `knightout`, `com.pomgrenade.knightout`.)
- The in-app brand name lives in `lib/app/brand.dart` (`Brand.name`).

## Game rules (final)
KnightOut is a fast, snappy **6×8** tactical chess variant (6 files a–f × 8 ranks 1–8),
built in pure Flutter (Impeller renderer, **no Flame engine**).

- **Setup:** knights are removed. Back rank **R B Q K B R** (king on d1/d8), pawns on
  ranks 2 and 7. Start FEN: `rbqkbr/pppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1`.
- **Pieces** move as in chess. Pawns may double-push from their start rank. **No en
  passant** (the FEN en-passant field must always be `-`).
- **Knight forge:** whenever a pawn **captures**, it immediately becomes a **Knight** on
  the capture square, including a capture onto the last rank (no promotion choice
  there). SAN writes it like a promotion: `cxd5=N`.
- **Promotion:** only a non-capturing pawn push to the last rank promotes, to Q, R, B
  or N (player's choice).
- **Castling** (king starts on the d-file, move encoded as the king's move):
  - O-O: K d→f, R f→e. e must be empty; d, e, f not attacked.
  - O-O-O: K d→b, R a→c. b and c must be empty; d, c, b not attacked.
  - Moving (or losing) the king or that rook removes the right.
- **Game end (automatic):** checkmate, stalemate, insufficient material (K v K, a
  single minor, or only same-coloured bishops), fifty-move rule (100 plies without a
  pawn move or capture), threefold repetition.
- **Notation:** SAN with `+`/`#`, `O-O`/`O-O-O`, `b8=Q`, `cxd5=N`.

Engine: `lib/engine/` (`GameState`, `Rules`, `Move`, `Notation`, FEN, Zobrist), with unit
tests in `test/engine/`. Rule changes need matching tests.

## Platform
- Target: Android only (Google Play 2026 compliance: compileSdk/targetSdk 36,
  minSdk 24, 16 KB page-size alignment, edge-to-edge, predictive back).
- Developed mostly from mobile + GitHub Actions CI.

## Architecture (3-folder rule)
| Folder | Contents | Rule |
| --- | --- | --- |
| `lib/engine/` | Board state, move generation, rules, AI | **Pure Dart. ZERO `package:flutter` / `dart:ui` imports.** Enforced by `test/engine/architecture_test.dart`. |
| `lib/board/` | Board widgets, `CustomPainter` layers, animations, shaders | May import engine; never the reverse. |
| `lib/app/` | Entry app widget, themes, splash, HUD, settings, navigation | May import engine and board. |

- Dependency direction: `app → board → engine`. Never import upward. The board gets its
  colours as a `BoardPalette` built in `lib/app/theme/chess_theme.dart`.
- `lib/main.dart` stays minimal: bootstrap + `runApp(KnightOutApp())`.
- Tests mirror `lib/` (`lib/engine/x.dart` → `test/engine/x_test.dart`). Engine logic must have unit tests.

## Design tokens: Sapphire & Champagne
All colours live in **`lib/app/theme/chess_theme.dart`** (`ChessTheme`), each hex value
written once. No colour literals (`Color(...)`, `Colors.*`, hex) anywhere else in
`lib/app` or `lib/board`; `test/app/theme/chess_theme_test.dart` enforces this.

| Token | Hex | Use |
| --- | --- | --- |
| `squareDark` | `#5678A0` | Sapphire squares (a1 and f8 are dark) |
| `squareLight` | `#EFD69A` | Champagne squares (f1 and a8 are light) |
| `pieceBlackRef` | `#171717` | Kosal black fill (reference only, never tint pieces) |
| `pieceWhiteRef` | `#F9EDDA` | Kosal white fill (reference only, never tint pieces) |
| `surface` | `#101B2C` | Midnight Slate: app background, splash, launcher icon background |
| `frame` | `#26384D` | 1–2 lp board frame, raised surfaces |
| `coordinateOnDark` | `#FFFFFF` | Coordinates on sapphire squares |
| `coordinateOnLight` | `#233044` | Coordinates on champagne squares |
| `markerDark` | `#101820` | Markers on champagne squares |
| `markerLight` | `#FFFFFF` | Markers on sapphire squares |
| `check` | `#C83F50` | Check ring and badge |
| `forgeGold` | `#FCBB01` | Brand gold: Knight-forge particles and ring |

Board: square cells, 3:4 board (6×8), no gaps or rounded corners, optional 1–2 lp
frame, small coordinates, must fit 320–430 lp wide phones.

## Pieces: Kosal only
- Pieces are the **12 official Kosal SVGs** from lichess-org/lila
  (`public/piece/kosal`), bundled **unmodified** in `assets/pieces/kosal/` with
  `LICENSE.txt` (AGPL-3.0-or-later, "the lila authors"). `test/board/kosal_pieces_test.dart`
  checks they stay byte-identical.
- **Never** substitute Unicode glyphs, AI art, another piece set, or edited/recoloured
  copies. If the files are missing or can't be fetched, stop and report it.
- `lib/board/kosal_pieces.dart` inlines the SVGs' CSS classes in memory (flutter_svg
  ignores `<style>`), then pre-rasterises them per cell size. Pieces fill 86–90 % of a
  cell (`pieceScale = 0.88`) and are never tinted.

## 120 FPS / Impeller guidelines
- Impeller is enabled explicitly in `AndroidManifest.xml`; don't disable it.
  `MainActivity` requests the display's highest refresh rate.
- Budget: ≤ 8.3 ms per frame (build + raster). Profile with `flutter run --profile`, never debug.
- Split the board into layered `CustomPainter`s (squares, markers, pieces, motion), each in a
  `RepaintBoundary`; repaint only the layer that changed. Pass `repaint:` listenables to painters
  instead of calling `setState` for per-frame animation.
- Drive animations with `AnimationController`/`Ticker`; avoid rebuilding the widget tree per frame.
- No allocations in `paint()`: cache `Paint`, `Path`, `TextPainter`, and `Picture`s/images; use `const` widgets.
- Avoid `saveLayer`, `Opacity`, `ClipRRect` with anti-alias on hot paths; prefer color alpha and `FragmentProgram` shaders
  (precompile at startup; shaders must be Impeller-compatible).
- Respect `MediaQuery.disableAnimations` (reduced motion): skip glides, forge and splash motion.
- Keep engine work (AI search) off the UI thread (`Isolate.run`).

## Security
Never commit keystores, `android/key.properties`, `.env*`, `google-services.json`, or Play Console JSON keys (all git-ignored).

## Before finishing ANY task, run and fix until clean (zero warnings)
```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```
CI (`.github/workflows/ci-android.yml`) gates on analyze + test, regenerates the launcher
icons from `assets/brand/knightout_logo_1024.png`, builds the debug APK and, on `main`,
publishes it to the rolling `dev-latest` pre-release as `KnightOut-debug.apk`. Release
bundles are built only via the manual `release-aab.yml` workflow.

## End-of-Task Rule (mandatory)
1. After pushing to `main`, if `gh` is authenticated, check or watch the latest CI run
   for the pushed commit and report its status (queued / in progress / success /
   failure, with the failing step if any):
   - `gh run list --branch main --limit 1` then `gh run watch <id>`, or, where only
     `gh api` works:
     `gh api "repos/distalmotim-one/KnightOut/actions/runs?branch=main&per_page=1"`.
2. **ALWAYS** end the final response with these two links:
   - APK: https://github.com/distalmotim-one/KnightOut/releases/download/dev-latest/KnightOut-debug.apk
   - Actions: https://github.com/distalmotim-one/KnightOut/actions
