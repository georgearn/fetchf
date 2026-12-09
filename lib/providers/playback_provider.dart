import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/models/track.dart';
import 'package:mornye/providers/download_queue_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/services/download_file_recovery.dart';
import 'package:mornye/services/history_database.dart';
import 'package:mornye/services/library_database.dart';
import 'package:mornye/services/track_file_resolver.dart';
import 'package:mornye/utils/file_access.dart';

class PlaybackState {
  const PlaybackState();
}

/// FetchF has no player of its own. A request to play a file opens it in
/// the phone's own player app; the file lookup is the one the app always
/// used for exports and deletes.
class PlaybackController extends Notifier<PlaybackState> {
  PlaybackController({LibraryDatabase? library, HistoryDatabase? history})
    : _library = library ?? LibraryDatabase.instance,
      _history = history ?? HistoryDatabase.instance;

  final LibraryDatabase _library;
  final HistoryDatabase _history;

  @override
  PlaybackState build() => const PlaybackState();

  Future<void> playHistoryQueue(
    List<DownloadHistoryItem> tracks, {
    required DownloadHistoryItem startItem,
  }) => openFile(startItem.filePath);

  Future<void> playLocalLibraryQueue(
    List<LocalLibraryItem> tracks, {
    required LocalLibraryItem startItem,
  }) => openFile(startItem.filePath);

  Future<void> playLocalPath({
    required String path,
    String? title,
    String? artist,
    String? album,
    String? coverUrl,
  }) => openFile(path);

  /// The files behind [tracks], from the downloads and the scanned library.
  Future<List<String?>> resolveTrackFilePaths(List<Track> tracks) async {
    if (tracks.isEmpty) return const [];
    final recovery = DownloadFileRecovery(history: _history);
    final (:paths, :missingHistoryIds) = await resolveTrackFiles(
      tracks,
      library: _library,
      history: _history,
      includeLocal: ref.read(settingsProvider).localLibraryEnabled,
      recoverDownload: (source, id) => recovery.recover(
        source,
        historyId: id,
        settings: ref.read(settingsProvider),
        knownMissing: true,
      ),
    );
    await ref
        .read(downloadHistoryProvider.notifier)
        .removeManyFromHistory(missingHistoryIds);
    return paths;
  }
}

final playbackProvider = NotifierProvider<PlaybackController, PlaybackState>(
  PlaybackController.new,
);
