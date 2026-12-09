import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/download_item.dart';
import 'package:mornye/providers/download_queue_provider.dart';

/// Fetches in progress, waiting or failed, shown above the finished files.
/// Finished ones move into the list below by themselves.
class LibraryQueueSection extends ConsumerWidget {
  const LibraryQueueSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(downloadQueueProvider);
    final items = [
      for (final i in state.items)
        if (i.status != DownloadStatus.completed &&
            i.status != DownloadStatus.skipped)
          i,
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final total = state.items.length;
    final done = state.items
        .where(
          (i) =>
              i.status == DownloadStatus.completed ||
              i.status == DownloadStatus.skipped,
        )
        .length;
    final failedCount = items
        .where((i) => i.status == DownloadStatus.failed)
        .length;
    final active = items
        .where((i) => i.status == DownloadStatus.downloading)
        .toList();
    final speed = active.fold<double>(0, (a, i) => a + i.speedMBps);
    final running = items.where(
      (i) =>
          i.status == DownloadStatus.downloading ||
          i.status == DownloadStatus.finalizing,
    );
    final partial = running.fold<double>(
      0,
      (a, i) => a + (i.progress > 0 ? i.progress.clamp(0.0, 1.0) : 0),
    );
    final notifier = ref.read(downloadQueueProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final failed = items.where((i) => i.status == DownloadStatus.failed);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Fetching · $done of $total done',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (failed.isNotEmpty)
                    TextButton(
                      onPressed: notifier.retryAllFailed,
                      child: const Text('Retry failed'),
                    ),
                  IconButton(
                    tooltip: state.isPaused ? 'Resume' : 'Pause',
                    icon: Icon(state.isPaused ? Icons.play_arrow : Icons.pause),
                    onPressed: notifier.togglePause,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(
                    value: total == 0 ? null : (done + partial) / total,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      '${active.length} downloading',
                      '${items.length - active.length - failedCount} waiting',
                      if (failedCount > 0) '$failedCount failed',
                      if (speed > 0) '${speed.toStringAsFixed(1)} MB/s',
                      if (state.isPaused) 'paused',
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            for (final i in items)
              ListTile(
                dense: true,
                title: Text(
                  i.track.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      switch (i.status) {
                        DownloadStatus.queued =>
                          'Waiting · ${i.track.artistName}',
                        DownloadStatus.failed =>
                          'Failed · ${i.error ?? i.track.artistName}',
                        _ => i.track.artistName,
                      },
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: i.status == DownloadStatus.failed
                          ? TextStyle(color: scheme.error)
                          : null,
                    ),
                    if (i.status == DownloadStatus.downloading ||
                        i.status == DownloadStatus.finalizing)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: LinearProgressIndicator(
                          value:
                              i.status == DownloadStatus.finalizing ||
                                  i.progress <= 0
                              ? null
                              : i.progress.clamp(0.0, 1.0),
                        ),
                      ),
                  ],
                ),
                trailing: i.status == DownloadStatus.failed
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Retry',
                            icon: const Icon(Icons.refresh),
                            onPressed: () => notifier.retryItem(i.id),
                          ),
                          IconButton(
                            tooltip: 'Dismiss',
                            icon: const Icon(Icons.close),
                            onPressed: () => notifier.dismissItem(i.id),
                          ),
                        ],
                      )
                    : IconButton(
                        tooltip: 'Cancel',
                        icon: const Icon(Icons.close),
                        onPressed: () => notifier.cancelItem(i.id),
                      ),
              ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
