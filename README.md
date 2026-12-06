# KnightOut

A fast, snappy **6×8 tactical chess variant** for Android, built in pure Flutter
(Impeller, no Flame). Knights are removed from the starting setup, and any pawn
that captures immediately becomes a Knight.

- App id: `com.pomgrenade.knightout` · min SDK 24 · target/compile SDK 36
- **Install the latest debug build on your phone:**
  [KnightOut-debug.apk](https://github.com/distalmotim-one/KnightOut/releases/download/dev-latest/KnightOut-debug.apk)
  (rolling `dev-latest` pre-release, rebuilt on every push to `main`)

## Rules

| | |
| --- | --- |
| Board | 6 files (a–f) × 8 ranks |
| Setup | `R B Q K B R` on the back rank, pawns on ranks 2 and 7, **no knights** |
| Knight forge | A pawn that **captures** immediately becomes a **Knight** (also on the last rank) |
| Promotion | A non-capturing push to the last rank promotes to Q, R, B or N |
| Castling | King on d1/d8. O-O: K→f, R f→e. O-O-O: K→b, R a→c |
| En passant | None |
| Game end | Checkmate, stalemate, insufficient material, fifty-move rule, threefold repetition |

Pass-and-play on one phone: tap or drag to move, with Undo, Flip and New game.

## Design

- **Sapphire & Champagne** board (`#5678A0` / `#EFD69A`) on Midnight Slate (`#101B2C`).
  All colour tokens live in `lib/app/theme/chess_theme.dart`.
- Pieces: the official [Kosal](https://github.com/lichess-org/lila/tree/master/public/piece/kosal)
  set by the lila authors, bundled unmodified under AGPL-3.0-or-later
  (see [`assets/pieces/kosal/LICENSE.txt`](assets/pieces/kosal/LICENSE.txt)).
- Brand logo and wordmarks: `assets/brand/`. The Android launcher icons are generated
  from the logo by `dart run tool/generate_launcher_icons.dart` (CI runs it on every build).

## Repo layout

| Path | Purpose |
| --- | --- |
| `lib/engine/` | Pure Dart game rules — **no Flutter imports** |
| `lib/board/` | Board rendering: `CustomPainter` layers, animations, shaders |
| `lib/app/` | Entry widget, theme tokens, splash, HUD, settings, navigation |
| `test/` | Unit and widget tests (mirrors `lib/`) |
| `assets/` | Brand art (`brand/`) and Kosal pieces (`pieces/kosal/`) |
| `tool/` | Dev scripts (launcher icon generator) |

See [`CLAUDE.md`](CLAUDE.md) for rules, architecture and the pre-finish checklist.

## Develop

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter run --profile   # judge performance in profile mode, never debug
```

CI (`.github/workflows/ci-android.yml`) runs on every push to `main` and every PR.
Analyze and test must pass before anything is built. It then builds the debug APK,
uploads it as the `knightout-debug-apk` artifact (kept 7 days) and, for `main`,
publishes it as `KnightOut-debug.apk` on the rolling
[`dev-latest`](https://github.com/distalmotim-one/KnightOut/releases/tag/dev-latest)
pre-release. Runs: <https://github.com/distalmotim-one/KnightOut/actions>.

## ⚠️ Never commit signing keys

This is a public repo. **Never commit** keystores (`*.jks`, `*.keystore`),
`android/key.properties`, `.env*`, `google-services.json` or Play Console JSON keys.
They are git-ignored; keep it that way. If a secret is ever pushed, treat it as
compromised and rotate it.

## Release builds (`release-aab.yml`)

The **Release AAB** workflow is manual (`workflow_dispatch`) and builds a signed
Play Store bundle. Add these in **Settings → Secrets and variables → Actions →
New repository secret**:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64 of your upload keystore: `base64 -w0 upload-keystore.jks` |
| `KEYSTORE_PASSWORD` | Keystore password |
| `KEY_ALIAS` | Key alias inside the keystore |
| `KEY_PASSWORD` | Key password |

Create a keystore once (keep it somewhere safe, outside the repo):

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
```

Then run **Actions → Release AAB → Run workflow** and download `knightout-release-aab`.

Local signed builds: create `android/key.properties` (git-ignored) with
`storePassword`, `keyPassword`, `keyAlias`, and `storeFile` (path relative to
`android/app/`). Without it, release builds fall back to debug signing so local
and public CI builds never break.
