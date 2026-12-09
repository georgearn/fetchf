import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/screens/home_tab.dart' show HomeTab, HomeTabMode;
import 'package:mornye/screens/repo_tab.dart';
import 'package:mornye/screens/library/library_tab.dart';
import 'package:mornye/screens/settings/settings_tab.dart';
import 'package:mornye/services/app_navigation_service.dart';

/// FetchF's one screen: Search, the Library with its downloads, and
/// Settings. Each tab keeps its own navigator so a page opened from it
/// stays inside it.
class FetchFShell extends ConsumerStatefulWidget {
  const FetchFShell({super.key});

  @override
  ConsumerState<FetchFShell> createState() => _FetchFShellState();
}

class _FetchFShellState extends ConsumerState<FetchFShell> {
  int _index = 1;
  final _keys = List.generate(4, (_) => GlobalKey<NavigatorState>());

  @override
  void dispose() {
    super.dispose();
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
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.search),
                    label: 'Search',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.library_music_outlined),
                    selectedIcon: const Icon(Icons.library_music),
                    label: l10n.navLibrary,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.extension_outlined),
                    selectedIcon: const Icon(Icons.extension),
                    label: l10n.navStore,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: const Icon(Icons.settings),
                    label: l10n.navSettings,
                  ),
                ],
              ),
      ),
    );
  }
}
