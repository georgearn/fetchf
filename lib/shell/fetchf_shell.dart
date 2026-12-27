import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import 'package:mornye/widgets/app_snack_bar.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/providers/extension_auto_update_provider.dart';
import 'package:mornye/screens/home_tab.dart' show HomeTab, HomeTabMode;
import 'package:mornye/screens/repo_tab.dart';
import 'package:mornye/screens/library/library_tab.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/services/app_navigation_service.dart';
import 'package:mornye/services/shell_navigation_service.dart';
import 'package:mornye/widgets/app_icon.dart';
import 'package:mornye/widgets/expressive_navigation_bar.dart';
import 'package:mornye/widgets/nav_destination_icons.dart';

/// FetchF's one screen: Search, the Library with its downloads, and
/// Settings. Each tab keeps its own navigator so a page opened from it
/// stays inside it.
class FetchFShell extends ConsumerStatefulWidget {
  const FetchFShell({super.key});

  @override
  ConsumerState<FetchFShell> createState() => _FetchFShellState();
}

class _FetchFShellState extends ConsumerState<FetchFShell>
    with WidgetsBindingObserver {
  int _index = 1;
  final _keys = List.generate(4, (_) => GlobalKey<NavigatorState>());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ShellNavigationService.registerTabSelectionHandler(
      owner: this,
      handler: (tab) => _select(switch (tab) {
        ShellTab.search || ShellTab.home => 0,
        ShellTab.library => 1,
        ShellTab.repository => 2,
        ShellTab.settings => 3,
        ShellTab.radio => 1,
      }),
    );
    // Off the startup path: waits for extensions, then installs updates.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(extensionAutoUpdateProvider.notifier).checkAfterStartup(),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ShellNavigationService.unregisterTabSelectionHandler(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(extensionAutoUpdateProvider.notifier).checkOnResume());
    }
  }

  void _select(int index) {
    if (index == _index) {
      _keys[index].currentState?.popUntil((route) => route.isFirst);
      return;
    }
    setState(() => _index = index);
  }

  Widget _tab(int index, Widget root) => Navigator(
    key: _keys[index],
    onGenerateRoute: (_) =>
        MaterialPageRoute<void>(builder: (_) => Scaffold(body: root)),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen(extensionAutoUpdateProvider, (_, notice) {
      if (notice == null) return;
      showAppSnackBar(
        context,
        content: Text(l10n.extensionsAutoUpdatedCount(notice.count)),
      );
    });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final navigator = _keys[_index].currentState;
        if (navigator != null && navigator.canPop()) {
          navigator.pop();
        } else if (_index != 1) {
          _select(1);
        } else {
          AppNavigationService.rootNavigatorKey.currentState?.maybePop();
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            _tab(0, const HomeTab(mode: HomeTabMode.search)),
            _tab(1, const LibraryTab()),
            _tab(2, const RepoTab()),
            _tab(3, const SettingsTab(asPage: true)),
          ],
        ),
        // Hidden while the keyboard is up, so the bar does not float above it.
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : FloatingChrome(
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: FloatingChrome.sideMargin,
                    right: FloatingChrome.sideMargin,
                    top: FloatingChrome.gap,
                  ),
                  child: FloatingNavigationBar(
                    selectedIndex: _index,
                    onDestinationSelected: _select,
                    blur: false,
                    destinations: [
                      NavigationDestination(
                        icon: const AppIcon(Icons.search),
                        selectedIcon: BouncingIcon(
                          child: const AppIcon(Icons.search),
                        ),
                        label: 'Search',
                      ),
                      NavigationDestination(
                        icon: const AppIcon(Icons.library_music_outlined),
                        selectedIcon: SlidingIcon(
                          child: const AppIcon(Icons.library_music),
                        ),
                        label: l10n.navLibrary,
                      ),
                      NavigationDestination(
                        icon: const AppIcon(Icons.extension_outlined),
                        selectedIcon: BouncingIcon(
                          child: const AppIcon(Icons.extension),
                        ),
                        label: l10n.navStore,
                      ),
                      NavigationDestination(
                        icon: const AppIcon(Icons.settings_outlined),
                        selectedIcon: SpinIcon(
                          child: const AppIcon(Icons.settings),
                        ),
                        label: l10n.navSettings,
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
