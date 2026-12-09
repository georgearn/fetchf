import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mornye/models/download_history.dart';
import 'package:mornye/providers/download_history_provider.dart';
import 'package:mornye/screens/library/library_item_sheet.dart';
import 'package:mornye/screens/library/library_queue_section.dart';
import 'package:mornye/utils/nav_bar_inset.dart';
import 'package:mornye/widgets/app_sliver_header.dart';

enum _Sort { artist, album, title, added }

/// The Library tab: everything fetched so far, sorted and shown as a list
/// or a grid, with a sheet that shows each file's tags.
class LibraryTab extends ConsumerStatefulWidget {
  const LibraryTab({super.key});

  @override
  ConsumerState<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends ConsumerState<LibraryTab> {
  _Sort _sort = _Sort.artist;
  bool _grid = false;
  String _query = '';
  final Set<String> _selected = {};

  bool get _selecting => _selected.isNotEmpty;

  void _toggle(DownloadHistoryItem i) => setState(() {
    if (!_selected.remove(i.id)) _selected.add(i.id);
  });

  void _tap(DownloadHistoryItem i) =>
      _selecting ? _toggle(i) : showLibraryItemSheet(context, i);

  String _key(DownloadHistoryItem i) => switch (_sort) {
    _Sort.artist => i.artistName,
    _Sort.album => i.albumName,
    _Sort.title => i.trackName,
    _Sort.added => '',
  };

  List<DownloadHistoryItem> _sorted(List<DownloadHistoryItem> all) {
    final q = _query.trim().toLowerCase();
    final items = [
      for (final i in all)
        if (q.isEmpty ||
            '${i.trackName} ${i.artistName} ${i.albumName}'
                .toLowerCase()
                .contains(q))
          i,
    ];
    int byTrack(DownloadHistoryItem a, DownloadHistoryItem b) {
      final disc = (a.discNumber ?? 0).compareTo(b.discNumber ?? 0);
      if (disc != 0) return disc;
      return (a.trackNumber ?? 0).compareTo(b.trackNumber ?? 0);
    }

    items.sort((a, b) {
      if (_sort == _Sort.added) return b.downloadedAt.compareTo(a.downloadedAt);
      final c = _key(a).toLowerCase().compareTo(_key(b).toLowerCase());
      if (c != 0) return c;
      final album = a.albumName.toLowerCase().compareTo(
        b.albumName.toLowerCase(),
      );
      if (album != 0) return album;
      return byTrack(a, b);
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(downloadHistoryProvider.select((s) => s.items));
    final items = _sorted(all);
    final showHeaders = _sort != _Sort.title && _sort != _Sort.added;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          AppSliverHeader.tabRoot(
            title: _selecting ? '${_selected.length} selected' : 'Library',
          ),
          const SliverToBoxAdapter(child: LibraryQueueSection()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Filter fetched files',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final s in _Sort.values)
                              ChoiceChip(
                                label: Text(switch (s) {
                                  _Sort.artist => 'Artist',
                                  _Sort.album => 'Album',
                                  _Sort.title => 'Title',
                                  _Sort.added => 'Recent',
                                }),
                                selected: _sort == s,
                                onSelected: (_) => setState(() => _sort = s),
                              ),
                          ],
                        ),
                      ),
                      if (_selecting) ...[
                        IconButton(
                          tooltip: 'Delete selected',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final chosen = [
                              for (final i in all)
                                if (_selected.contains(i.id)) i,
                            ];
                            final n = await deleteLibraryItems(
                              context,
                              ref,
                              chosen,
                            );
                            if (n != null && mounted) {
                              setState(_selected.clear);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Clear selection',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_selected.clear),
                        ),
                      ],
                      IconButton(
                        tooltip: _grid ? 'List view' : 'Grid view',
                        icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
                        onPressed: () => setState(() => _grid = !_grid),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('Nothing fetched yet')),
            )
          else if (_grid)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) => _GridCell(
                  item: items[i],
                  selected: _selected.contains(items[i].id),
                  onTap: () => _tap(items[i]),
                  onLongPress: () => _toggle(items[i]),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                final header =
                    showHeaders && (i == 0 || _key(items[i - 1]) != _key(item));
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (header)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Text(
                          _key(item).isEmpty ? 'Unknown' : _key(item),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    _Row(
                      item: item,
                      selected: _selected.contains(item.id),
                      onTap: () => _tap(item),
                      onLongPress: () => _toggle(item),
                    ),
                  ],
                );
              },
            ),
          const NavBarSliverSpacer(),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover(this.url, {this.size});

  final String? url;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.audio_file_outlined)),
    );
    final u = url;
    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: u == null || u.isEmpty
            ? fallback
            : Image.network(
                u,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final DownloadHistoryItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) => ListTile(
    selected: selected,
    leading: _Cover(item.coverUrl, size: 48),
    title: Text(item.trackName, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(
      '${item.artistName} · ${item.albumName}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: Text(item.format?.toUpperCase() ?? ''),
    onTap: onTap,
    onLongPress: onLongPress,
  );
}

class _GridCell extends StatelessWidget {
  const _GridCell({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final DownloadHistoryItem item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    onLongPress: onLongPress,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Cover(item.coverUrl),
              if (selected)
                const Align(
                  alignment: Alignment.topRight,
                  child: Icon(Icons.check_circle),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(item.trackName, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(
          item.artistName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}
