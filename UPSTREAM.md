# Pulling updates from upstream

Upstream is `mornyeapp/Mornye`. FetchF only cares about extensions and
fetching files, so when checking upstream for changes, look at these paths
and ignore the rest (player, radio, podcasts, lyrics, Link, Cast, desktop,
themes, home feeds).

A GitHub Action (`.github/workflows/upstream-sync.yml`, running
`.github/scripts/port-upstream.sh`) brings these changes in. For each new
upstream commit that touches a path in `.github/upstream-watch-paths.txt`
(keep it in step with this file), it applies only the changes to those
paths, checks the result (Rust tests, Dart analysis), pushes it to `main`
and starts an APK build. Commits about the removed converter are skipped.
If a commit doesn't apply, nothing is pushed and the run fails with the
commit and files to port by hand. After porting by hand, write the upstream
commit you reached into `.github/upstream-synced`; the next run starts from
there. The workflow is started by hand several times a day, with a daily
timer as a fallback.

To check by hand:

```bash
git fetch upstream
git log --oneline HEAD..upstream/main -- <paths below>
git diff HEAD upstream/main -- <paths below>
```

Merge a path only if it changed upstream and FetchF has not diverged there.
Paths marked (diverged) were edited here, so port the upstream change by hand.

## Keeping extensions working

The app refuses an extension that needs a newer app version
(`minAppVersion`) or runtime feature (`requiredRuntimeFeatures`) than
FetchF reports in `lib/constants/app_info.dart` and
`SUPPORTED_RUNTIME_FEATURES` in
`rust_backend/crates/extensions/src/environment.rs`. A weekly GitHub
Action (`.github/workflows/extension-compat.yml`, running
`scripts/check_extension_compat.py`) compares these with Mornye and
with every extension in the registries listed in
`.github/extension-registries.txt`, and reports a gap before it stops
fetching. The same workflow runs the extension runtime and network
tests on every change to `rust_backend/`.

Raise `AppInfo.version` only once FetchF provides everything that
Mornye version gives extensions.

## Extensions

- `rust_backend/crates/extensions/` : the JS runtime, extension loading, the store and repository code
- `rust_backend/crates/providers/` : provider contracts
- `rust_backend/crates/network/` : HTTP, TLS and retry handling
- `rust_backend/crates/core/` : shared types and helpers
- `rust_backend/crates/mobile/src/extensions.rs`, `repository.rs`, `manager.rs`
- `lib/providers/extension_provider.dart`, `extension_provider_priority.dart`
- `lib/providers/repo_provider.dart`
- `lib/providers/extension_auto_update_provider.dart`
- `lib/models/extension.dart`
- `lib/services/extension_storage_service.dart`, `extension_link_resolver.dart`
- `lib/controllers/extension_action_forms.dart`, `extension_auth_launcher.dart`
- `lib/screens/repo_tab.dart`, `lib/screens/repo/`
- `lib/screens/settings/extensions_page*.dart`, `extension_detail_page*.dart`
- `lib/screens/settings/provider_priority*_page.dart`, `metadata_provider_priority_page.dart`
- `android/app/src/main/kotlin/com/zarz/mornye/ExtensionAuthCallbacks.kt`, `MainActivityExtensionIntents.kt`

## Search and fetching

- `lib/providers/track_provider.dart`, `explore_provider.dart`
- `lib/controllers/home_search_logic.dart`
- `lib/screens/home_tab*.dart` (diverged: Search is its own tab here)
- `lib/services/platform_bridge.dart` and `lib/services/platform_bridge/`
- `rust_backend/crates/mobile/src/lib.rs` (diverged: Cast and Link modules removed)

## Download queue and finalization

- `lib/providers/download_queue_*.dart`, `download_progress.dart`, `download_history_provider*.dart`
- `lib/models/download_item.dart`, `download_history.dart`, `download_result.dart`, `track.dart`
- `lib/services/download_*.dart`, `native_download_*.dart`, `network_download_staging.dart`
- `lib/services/ffmpeg_*.dart`, `metadata_*.dart`, `cover_*.dart`, `folder_cover_file.dart`, `motion_artwork_download.dart`
- `rust_backend/crates/mobile/src/` : `tags.rs`, `metadata.rs`, `ffmpeg.rs`, `hires.rs`, `filename.rs`, `progress.rs`, `cancellation.rs`, `native_id3.rs`, `native_ac4_mp4.rs`, `network_tags.rs`
- `android/app/src/main/kotlin/com/zarz/mornye/`: `DownloadService*.kt`, `NativeDownloadFinalizer.kt`, `NativeFinalizer*.kt`, `NativeFlacConversion.kt`, `NativeHistoryStore.kt`, `NativeMediaWorkspace.kt`, `NativeResourcePools.kt`, `NativeWorkerPolicy.kt`, `NativeReplayGainPolicy.kt`, `Saf*.kt`, `BackgroundWorkService.kt`, `ForegroundServiceStartPolicy.kt`, `ForegroundWorkLock.kt`, `ProgressStreamRelay.kt`
- `lib/screens/settings/download_settings_page*.dart`, `download_fallback_extensions_page.dart`, `files_settings_page*.dart`, `metadata_settings_page.dart`

## Build inputs that affect all of the above

- `rust_backend/Cargo.toml`, `Cargo.lock` (diverged: Cast, Link and desktop crates removed; keep `--locked` consistent)
- `rust_backend/rust-toolchain.toml`, `rust_backend/vendor/`
- `.fvmrc`, `pubspec.yaml` (diverged), `android/app/build.gradle.kts` (diverged: minSdk 33, arm64 only)

## Ignore

Player, Media3, USB audio, equalizer, lyrics, podcasts, radio, Link, Cast,
Discord, desktop shell, widgets, Android Auto, Mornye theme, l10n for
removed screens, and everything under `docs/` and `readme/`.
