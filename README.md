# KnightOut

A fast, snappy **6×8 tactical chess variant** for Android, built in pure Flutter
(Impeller, no Flame). Knights are removed from the starting setup, and any pawn
that captures immediately becomes a Knight.

- App id: `com.pomgrenade.knightout` · min SDK 24 · target/compile SDK 36

## Repo layout

| Path | Purpose |
| --- | --- |
| `lib/engine/` | Pure Dart game rules — **no Flutter imports** |
| `lib/board/` | Board rendering: `CustomPainter` layers, animations, shaders |
| `lib/app/` | Entry widget, themes, audio, settings, navigation |
| `test/` | Unit and widget tests (mirrors `lib/`) |

See [`CLAUDE.md`](CLAUDE.md) for rules, architecture and the pre-finish checklist.

## Develop

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

CI (`.github/workflows/ci-android.yml`) runs on every push to `main` and every PR,
and uploads a debug APK artifact (kept 7 days) you can install on a phone: open the
workflow run → **Artifacts** → `knightout-debug-apk`.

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
