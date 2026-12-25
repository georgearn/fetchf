import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/controllers/clickable_metadata.dart' show pushPage;
import 'package:mornye/screens/settings/about_page.dart';
import 'package:mornye/screens/settings/app_settings_page.dart';
import 'package:mornye/screens/settings/appearance_settings_page.dart';
import 'package:mornye/screens/settings/cache_management_page.dart';
import 'package:mornye/screens/settings/download_settings_page.dart';
import 'package:mornye/screens/settings/extensions_page.dart';
import 'package:mornye/screens/settings/files_settings_page.dart';
import 'package:mornye/screens/settings/library_settings_page.dart';
import 'package:mornye/screens/settings/log_screen.dart';
import 'package:mornye/screens/settings/metadata_settings_page.dart';
import 'package:mornye/utils/nav_bar_inset.dart';
import 'package:mornye/widgets/app_sliver_header.dart';
import 'package:mornye/widgets/settings_group.dart';

/// One row of the settings list and the page it opens.
class _Entry {
  const _Entry(this.icon, this.title, this.subtitle, this.page);

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget Function() page;
}

/// The Settings tab: a plain list of pages grouped by purpose.
class SettingsTab extends ConsumerWidget {
  const SettingsTab({super.key, this.asPage = false});

  final bool asPage;

  static final _groups = <String, List<_Entry>>{
    'Fetching': [
      _Entry(
        Icons.download_outlined,
        'Downloads',
        'Quality, services and concurrency',
        () => const DownloadSettingsPage(),
      ),
      _Entry(
        Icons.extension_outlined,
        'Repo and extensions',
        'Installed sources and fallbacks',
        () => const ExtensionsPage(),
      ),
      _Entry(
        Icons.folder_outlined,
        'Files',
        'Folders, naming and organizing',
        () => const FilesSettingsPage(),
      ),
    ],
    'Library': [
      _Entry(
        Icons.library_music_outlined,
        'Library folders',
        'Scan sources and duplicates',
        () => const LibrarySettingsPage(),
      ),
      _Entry(
        Icons.sell_outlined,
        'Tags and metadata',
        'Providers, priority and separators',
        () => const MetadataSettingsPage(),
      ),
    ],
    'App': [
      _Entry(
        Icons.palette_outlined,
        'Appearance',
        'Theme, colors and language',
        () => const AppearanceSettingsPage(),
      ),
      _Entry(
        Icons.tune,
        'General',
        'App behavior',
        () => const AppSettingsPage(),
      ),
      _Entry(
        Icons.storage_outlined,
        'Cache',
        'Clear stored data',
        () => const CacheManagementPage(),
      ),
      _Entry(
        Icons.bug_report_outlined,
        'Logs',
        'Diagnostics',
        () => const LogScreen(),
      ),
      _Entry(
        Icons.info_outline,
        'About',
        'A playerless fork of Mornye',
        () => const AboutPage(),
      ),
    ],
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const AppSliverHeader.tabRoot(title: 'Settings'),
          for (final group in _groups.entries)
            ...settingsSectionSlivers(
              title: group.key,
              children: [
                for (final e in group.value)
                  SettingsItem(
                    icon: e.icon,
                    title: e.title,
                    subtitle: e.subtitle,
                    onTap: () => pushPage<void>(context, (_) => e.page()),
                  ),
              ],
            ),
          const NavBarSliverSpacer(),
        ],
      ),
    );
  }
}
