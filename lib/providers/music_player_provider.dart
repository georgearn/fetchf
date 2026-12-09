import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/models/track.dart';
import 'package:mornye/services/history_database.dart';

export 'package:mornye/services/playable_media.dart'
    show playableFromHistory, playableFromLocal;

/// FetchF has no player. These providers keep the names the library, queue
/// and tag screens read, and answer as an app that never plays anything:
/// nothing is current, nothing is playing, and a play request does nothing.
class InertPlayer {
  const InertPlayer();

  String get unknownTitle => '';
  String get unknownArtist => '';
  dynamic get dependencies => this;

  /// Any call answers with a finished future, so `await` and `unawaited`
  /// work and nothing happens.
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

typedef MusicPlayerController = InertController;
typedef MusicPlayerRuntime = InertPlayer;

const InertPlayer musicPlayerRuntime = InertPlayer();

final musicPlayerRuntimeProvider = Provider<dynamic>((ref) => musicPlayerRuntime);

/// What the screens ask of the player: every request is ignored.
class InertController {
  const InertController();

  Future<void> enqueueMedia(dynamic media, {bool playNext = false}) async {}

  Future<void> togglePlayPause([dynamic playing]) async {}

  Future<void> playAll(dynamic media, {int initialIndex = 0}) async {}

  Future<void> setShuffle(bool value) async {}

  Future<bool> shuffleLibrary({String? artist}) async => false;

  Future<void> enqueueLibraryItems(
    dynamic items, {
    bool playNext = false,
  }) async {}

  Future<void> playQueuedItemNext(dynamic item) async {}

  Future<void> next() async {}

  Future<void> previous() async {}
}

final musicPlayerControllerProvider = Provider<InertController>(
  (ref) => const InertController(),
);
final playerUiEnabledProvider = Provider<bool>((ref) => false);
final activeRemotePlaybackProvider = Provider<dynamic>((ref) => null);
final soundsBesideRemoteProvider = Provider<bool>((ref) => false);
final currentMediaItemProvider = StreamProvider<MediaItem?>(
  (ref) => Stream<MediaItem?>.value(null),
);
final localMediaItemProvider = currentMediaItemProvider;
final playbackPlayingProvider = Provider<bool>((ref) => false);
final playbackLoadingProvider = Provider<bool>((ref) => false);
final playbackPositionProvider = Provider<Duration>((ref) => Duration.zero);
final playQueueProvider = StreamProvider<List<MediaItem>>(
  (ref) => Stream<List<MediaItem>>.value(const []),
);
final currentQueueIndexProvider = Provider<int>((ref) => -1);
final playbackResumeProvider = FutureProvider<dynamic>((ref) async => null);

typedef MediaPlaybackUi = ({bool isCurrent, bool isPlaying, bool isLoading});

const MediaPlaybackUi _notCurrent = (
  isCurrent: false,
  isPlaying: false,
  isLoading: false,
);

typedef PlaybackRowKey = ({String id, String path});

bool mediaItemPlaysRow(MediaItem? item, PlaybackRowKey row) => false;

final mediaItemPlaybackUiProvider = Provider.autoDispose
    .family<MediaPlaybackUi, PlaybackRowKey>((ref, row) => _notCurrent);

typedef CatalogTrackKey = ({String id, String isrc, String matchKey});

CatalogTrackKey catalogTrackKey(Track track) => (
  id: track.id.trim(),
  isrc: HistoryDatabase.normalizeIsrc(track.isrc),
  matchKey: HistoryDatabase.matchKeyFor(track.name, track.artistName),
);

final catalogTrackPlaybackUiProvider = Provider.autoDispose
    .family<MediaPlaybackUi, CatalogTrackKey>((ref, key) => _notCurrent);
