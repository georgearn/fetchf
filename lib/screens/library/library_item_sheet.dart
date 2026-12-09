import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/download_history.dart';
import 'package:mornye/providers/download_history_provider.dart';
import 'package:mornye/providers/playback_provider.dart';
import 'package:mornye/providers/settings_provider.dart';
import 'package:mornye/services/metadata_cover_resources.dart';
import 'package:mornye/services/metadata_persistence_service.dart';
import 'package:mornye/utils/file_access.dart';

/// Removes [items] from the device and from the library after a confirmation.
/// Returns how many files were deleted, or null when the user cancelled.
Future<int?> deleteLibraryItems(
  BuildContext context,
  WidgetRef ref,
  List<DownloadHistoryItem> items,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        items.length == 1 ? 'Delete file?' : 'Delete ${items.length} files?',
      ),
      content: const Text(
        'The files are removed from storage and cannot be restored.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true) return null;
  final gone = <String>[];
  for (final item in items) {
    if (await deleteFile(item.filePath)) gone.add(item.id);
  }
  await ref.read(downloadHistoryProvider.notifier).removeManyFromHistory(gone);
  if (context.mounted) {
    final failed = items.length - gone.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed == 0
              ? 'Deleted ${gone.length} file(s)'
              : 'Deleted ${gone.length}, $failed could not be deleted',
        ),
      ),
    );
  }
  return gone.length;
}

/// The sheet for one fetched file: edit its tags, open it or delete it.
void showLibraryItemSheet(BuildContext context, DownloadHistoryItem item) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _ItemSheet(item: item),
    ),
  );
}

class _ItemSheet extends ConsumerStatefulWidget {
  const _ItemSheet({required this.item});

  final DownloadHistoryItem item;

  @override
  ConsumerState<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends ConsumerState<_ItemSheet> {
  late final Map<String, TextEditingController> _c;
  bool _saving = false;

  static const _fields = <(String, String)>[
    ('title', 'Title'),
    ('artist', 'Artist'),
    ('album', 'Album'),
    ('album_artist', 'Album artist'),
    ('track_number', 'Track number'),
    ('disc_number', 'Disc number'),
    ('date', 'Year / date'),
    ('genre', 'Genre'),
    ('composer', 'Composer'),
    ('label', 'Label'),
  ];

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    final initial = <String, String>{
      'title': i.trackName,
      'artist': i.artistName,
      'album': i.albumName,
      'album_artist': i.albumArtist ?? '',
      'track_number': '${i.trackNumber ?? ''}',
      'disc_number': '${i.discNumber ?? ''}',
      'date': i.releaseDate ?? '',
      'genre': i.genre ?? '',
      'composer': i.composer ?? '',
      'label': i.label ?? '',
    };
    _c = {
      for (final e in initial.entries)
        e.key: TextEditingController(text: e.value),
    };
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _c[k]!.text.trim();

  Future<void> _save() async {
    final i = widget.item;
    setState(() => _saving = true);
    final covers = MetadataCoverResources();
    final result = await MetadataPersistenceService(covers: covers).save(
      MetadataSaveRequest(
        filePath: i.filePath,
        metadata: {for (final f in _fields) f.$1: _t(f.$1)},
        artistTagMode: ref.read(settingsProvider).artistTagMode,
        preserveUnspecifiedTags: true,
      ),
    );
    if (!mounted) return;
    if (result.failure != null) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not write tags (${result.failure!.name})'),
        ),
      );
      return;
    }
    String? orNull(String k) => _t(k).isEmpty ? null : _t(k);
    await ref
        .read(downloadHistoryProvider.notifier)
        .updateMetadataForItem(
          id: i.id,
          trackName: _t('title'),
          artistName: _t('artist'),
          albumName: _t('album'),
          albumArtist: orNull('album_artist'),
          trackNumber: int.tryParse(_t('track_number')),
          discNumber: int.tryParse(_t('disc_number')),
          releaseDate: orNull('date'),
          genre: orNull('genre'),
          composer: orNull('composer'),
          label: orNull('label'),
        );
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Tags saved')));
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          for (final f in _fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: _c[f.$1],
                keyboardType: f.$1.endsWith('number')
                    ? TextInputType.number
                    : TextInputType.text,
                decoration: InputDecoration(
                  labelText: f.$2,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          Text(
            '${i.format?.toUpperCase() ?? ''} ${i.quality ?? ''}\n${i.filePath}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: _saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('Save tags'),
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open file'),
                  onPressed: () => ref
                      .read(playbackProvider.notifier)
                      .playLocalPath(path: i.filePath),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: const Text('Delete'),
                  onPressed: () async {
                    final n = await deleteLibraryItems(context, ref, [i]);
                    if (n != null && n > 0 && context.mounted) {
                      Navigator.pop(context);
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
