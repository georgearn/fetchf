# FetchF

FetchF is an Android app for fetching music files and managing them. It is a
fork of [Mornye](https://github.com/mornyeapp/Mornye) with everything that is
not about getting and organizing files taken out: there is no player, radio,
podcasts, audiobooks, desktop app or phone-to-computer Link.

## Tabs

- **Search**: search or paste a supported URL, then queue downloads.
- **Library**: everything you fetched. Sort by artist, album, title or recent,
  switch between list and grid, filter by text, edit tags, open a file in your
  own player, and delete files. Long-press to select several.
- **Repo**: browse and install the extensions that provide search and download
  sources.
- **Settings**: downloads, extensions, files, library folders, tags and
  metadata, appearance, cache, logs.

## Requirements

Android 13 or newer, 64-bit ARM (arm64-v8a).

## Install

Every push to `main` builds an APK. Open the latest run of the **Android APK**
workflow under the Actions tab and download the `FetchF-arm64` artifact. It
holds `FetchF-arm64.apk` and a `SHA256SUMS.txt` to check it against.

Builds install over each other as long as they are signed with the same key.
If you ever switch signing keys, uninstall the old build first.

## Building

The workflow in [`.github/workflows/android.yml`](.github/workflows/android.yml)
builds an arm64-only release APK with `scripts/build_android.sh --lite`. The
Discord SDK is left out of the build.

To build locally you need the Flutter version in `.fvmrc`, the Android SDK and
NDK 30.0.16248370, and the Rust toolchain pinned in `rust_backend/`.

```bash
MORNYE_RUST_ANDROID_ABIS=arm64-v8a bash scripts/build_android.sh --lite
```

### Release signing

Add these repository secrets (Settings, Secrets and variables, Actions) so every
build is signed with your key:

| Secret | Value |
|---|---|
| `KEYSTORE_BASE64` | the keystore file, base64 encoded |
| `KEY_ALIAS` | the key alias |
| `KEYSTORE_PASSWORD` | the keystore password |
| `KEY_PASSWORD` | the key password, optional if it equals the keystore password |

Without them the workflow generates a key once and keeps it in the Actions
cache, which GitHub can drop after a week without use. Back up your keystore:
losing it means everyone must uninstall before updating.

### Releases

Pushing a tag such as `v1.0.0` also publishes a GitHub release with the APK
attached.

## Credits and license

FetchF is built on [Mornye](https://github.com/mornyeapp/Mornye) by zarzet and
its contributors. It is licensed under the
[GNU Lesser General Public License v3.0 only](LICENSE) together with the
incorporated [GNU GPL v3.0 terms](COPYING). Third-party components keep their
own license notices.

The software is provided as is, without warranty. No copyrighted content is
hosted or distributed by this repository. You are responsible for making sure
your use complies with the law and with the terms of the services you fetch
from.
