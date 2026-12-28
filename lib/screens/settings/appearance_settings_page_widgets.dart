part of 'appearance_settings_page.dart';

class _MornyeGlassClaritySlider extends ConsumerWidget {
  const _MornyeGlassClaritySlider();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clarity = ref.watch(
      themeProvider.select((settings) => settings.mornyeGlassClarity),
    );
    final notifier = ref.read(themeProvider.notifier);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    // Match the renderer's policy without changing the stored clarity value.
    final contrastBlocked = ref.watch(
      mornyeGlassContrastBlockedProvider(MediaQuery.highContrastOf(context)),
    );
    final adjustable = !contrastBlocked && ref.watch(mornyeBlurEnabledProvider);
    return Padding(
      padding: settingsRowPadding(
        context,
        const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.appearanceGlassClarity, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            l10n.appearanceGlassClaritySubtitle,
            style: theme.textTheme.bodySmall,
          ),
          if (!adjustable) ...[
            const SizedBox(height: 8),
            Text(
              contrastBlocked
                  ? l10n.appearanceGlassClarityHighContrast(
                      l10n.appearanceForceBlur,
                    )
                  : l10n.appearanceGlassClarityBlurOff(
                      l10n.appearanceForceBlur,
                    ),
              key: const ValueKey('mornye-glass-clarity-unavailable'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      for (final color in [
                        theme.colorScheme.primary,
                        const Color(0xff277f94),
                        const Color(0xffc69756),
                      ])
                        // Preview light glass over a light backdrop, as in the
                        // app. Dense sample colors make white glass look gray.
                        theme.brightness == Brightness.light
                            ? Color.lerp(Colors.white, color, 0.4)!
                            : color,
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: MornyeGlassPanel(
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          const AppIcon.adaptive(Icons.music_note_rounded),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Mornye',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          const AppIcon.adaptive(Icons.play_arrow_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          AppSlider(
            key: const ValueKey('mornye-glass-clarity'),
            value: clarity,
            divisions: 20,
            label: '${(clarity * 100).round()}%',
            semanticLabel: l10n.appearanceGlassClarity,
            onChanged: adjustable
                ? (value) =>
                      notifier.setMornyeGlassClarity(value, persist: false)
                : null,
            onChangeEnd: adjustable ? notifier.setMornyeGlassClarity : null,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.appearanceGlassTinted,
                style: theme.textTheme.bodySmall,
              ),
              Text(l10n.appearanceGlassClear, style: theme.textTheme.bodySmall),
            ],
          ),
          if (adjustable && clarity >= 0.9) ...[
            const SizedBox(height: 8),
            Text(
              l10n.appearanceGlassClearPerformance,
              key: const ValueKey('mornye-glass-clear-performance'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MornyeAccentPicker extends StatelessWidget {
  const _MornyeAccentPicker({required this.selected, required this.onChanged});

  final MornyeAccent selected;
  final ValueChanged<MornyeAccent> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labels = {
      MornyeAccent.red: l10n.appearanceAccentRed,
      MornyeAccent.orange: l10n.appearanceAccentOrange,
      MornyeAccent.green: l10n.appearanceAccentGreen,
      MornyeAccent.teal: l10n.appearanceAccentTeal,
      MornyeAccent.blue: l10n.appearanceAccentBlue,
      MornyeAccent.purple: l10n.appearanceAccentPurple,
      MornyeAccent.pink: l10n.appearanceAccentPink,
    };
    // A desktop form's accent row: small swatches, a dot on the chosen one.
    if (MornyeSettingsForm.of(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final accent in MornyeAccent.values)
              _formSwatch(context, accent, labels[accent]!),
          ],
        ),
      );
    }
    return Padding(
      padding: settingsRowPadding(context, const EdgeInsets.all(16)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const count = 7;
          assert(MornyeAccent.values.length == count);
          final width = constraints.maxWidth;
          if (MornyeSettingsTheme.desktopList(context)) {
            // A computer sets small swatches from the row's leading edge.
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final accent in MornyeAccent.values)
                    _swatch(context, accent, labels[accent]!, _desktop),
                ],
              ),
            );
          }
          final roomy = width >= count * _full + (count - 1) * 8;
          // A phone is a little too narrow for seven full swatches: shrink
          // them to one row rather than leave the last one on its own.
          final size = roomy
              ? _full
              : ((width - (count - 1) * 6) / count).clamp(_smallest, _full);
          final swatches = [
            for (final accent in MornyeAccent.values)
              _swatch(context, accent, labels[accent]!, size),
          ];
          if (roomy || size * count > width) {
            return Wrap(spacing: 8, runSpacing: 8, children: swatches);
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: swatches,
          );
        },
      ),
    );
  }

  static const double _full = 48;
  static const double _smallest = 36;
  static const double _desktop = 24;

  Widget _formSwatch(BuildContext context, MornyeAccent accent, String label) {
    final color = MornyeTheme.accentColor(accent, Theme.of(context).brightness);
    final chosen = selected == accent;
    return Semantics(
      button: true,
      selected: chosen,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => onChanged(accent),
            child: Container(
              width: 16,
              height: 16,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.2),
                  width: 0.5,
                ),
              ),
              child: chosen
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(dimension: 6),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _swatch(
    BuildContext context,
    MornyeAccent accent,
    String label,
    double size,
  ) {
    final color = MornyeTheme.accentColor(accent, Theme.of(context).brightness);
    final foreground =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Semantics(
      selected: selected == accent,
      child: IconButton(
        tooltip: label,
        onPressed: () => onChanged(accent),
        style: IconButton.styleFrom(
          backgroundColor: color,
          foregroundColor: foreground,
          minimumSize: Size.square(size),
          fixedSize: Size.square(size),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: selected == accent
            ? AppIcon(Icons.check, size: size < _smallest ? 14 : null)
            : SizedBox.square(dimension: size < _smallest ? 14 : 24),
      ),
    );
  }
}

class _ColorPalettePicker extends StatelessWidget {
  final int currentColor;
  final ValueChanged<Color> onColorSelected;
  const _ColorPalettePicker({
    required this.currentColor,
    required this.onColorSelected,
  });

  static const _colors = [
    Color(0xFF1DB954),
    Color(0xFF6750A4),
    Color(0xFF0061A4),
    Color(0xFF006E1C),
    Color(0xFFBA1A1A),
    Color(0xFF984061),
    Color(0xFF7D5260),
    Color(0xFF006874),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _colors.map((color) {
          final isSelected = color.toARGB32() == currentColor;
          final colorHex = color
              .toARGB32()
              .toRadixString(16)
              .padLeft(8, '0')
              .toUpperCase();
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: context.l10n.appearanceSelectAccentColor(colorHex),
              child: GestureDetector(
                onTap: () => onColorSelected(color),
                child: _ColorPaletteItem(color: color, isSelected: isSelected),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ColorPaletteItem extends StatelessWidget {
  final Color color;
  final bool isSelected;

  const _ColorPaletteItem({required this.color, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: color,
      brightness: Theme.of(context).brightness,
    );
    final size = 64.0;

    return Stack(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: Container(color: scheme.primaryContainer)),
                    Expanded(child: Container(color: scheme.tertiaryContainer)),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Container(color: scheme.secondaryContainer),
                    ),
                    Expanded(child: Container(color: scheme.surfaceContainer)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (isSelected)
          Positioned.fill(
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: AppIcon(Icons.check, size: 16, color: scheme.primary),
              ),
            ),
          ),
      ],
    );
  }
}

class _ThemeModeSelector extends StatelessWidget {
  final ThemeMode currentMode;
  final ValueChanged<ThemeMode> onChanged;
  const _ThemeModeSelector({
    required this.currentMode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (context.isMornye) {
      final labels = {
        ThemeMode.system: context.l10n.appearanceThemeSystem,
        ThemeMode.light: context.l10n.appearanceThemeLight,
        ThemeMode.dark: context.l10n.appearanceThemeDark,
      };
      return Padding(
        padding: settingsRowPadding(
          context,
          EdgeInsets.symmetric(
            horizontal: context.tokens.rowPaddingH,
            vertical: 12,
          ),
        ),
        child: MornyeSegmentedControl(
          labels: labels.values.toList(),
          selectedIndex: labels.keys.toList().indexOf(currentMode),
          onChanged: (index) => onChanged(labels.keys.elementAt(index)),
          samplesBackdrop: false,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SettingsSegmentedChoice<ThemeMode>(
        selected: currentMode,
        onChanged: onChanged,
        options: [
          SettingsSegmentOption(
            value: ThemeMode.system,
            icon: Icons.brightness_auto,
            label: context.l10n.appearanceThemeSystem,
          ),
          SettingsSegmentOption(
            value: ThemeMode.light,
            icon: Icons.light_mode,
            label: context.l10n.appearanceThemeLight,
          ),
          SettingsSegmentOption(
            value: ThemeMode.dark,
            icon: Icons.dark_mode,
            label: context.l10n.appearanceThemeDark,
          ),
        ],
      ),
    );
  }
}

/// Scales the whole app. The size applies when the slider is released, so
/// the slider does not move under the pointer while it is dragged.
class _InterfaceSizeSlider extends ConsumerWidget {
  const _InterfaceSizeSlider();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return SettingsPercentSlider(
      sliderKey: const ValueKey('interface-size-slider'),
      title: l10n.appearanceInterfaceSize,
      description: l10n.appearanceInterfaceSizeDescription,
      lowLabel: l10n.appearanceInterfaceSizeSmaller,
      highLabel: l10n.appearanceInterfaceSizeLarger,
      min: minInterfaceScale,
      max: maxInterfaceScale,
      divisions: 10,
      saved: ref.watch(
        settingsProvider.select((settings) => settings.interfaceScale),
      ),
      onCommitted: ref.read(settingsProvider.notifier).setInterfaceScale,
    );
  }
}

/// How fast the app's own motion plays ([MotionPace]), in quarter steps
/// from half to twice the designed speed.
class _AnimationSpeedSlider extends ConsumerWidget {
  const _AnimationSpeedSlider();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return SettingsPercentSlider(
      sliderKey: const ValueKey('animation-speed-slider'),
      title: l10n.appearanceAnimationSpeed,
      description: l10n.appearanceAnimationSpeedDescription,
      lowLabel: l10n.appearanceAnimationSpeedSlower,
      highLabel: l10n.appearanceAnimationSpeedFaster,
      min: minAnimationSpeed,
      max: maxAnimationSpeed,
      divisions: 6,
      saved: ref.watch(
        settingsProvider.select((settings) => settings.animationSpeed),
      ),
      onCommitted: ref.read(settingsProvider.notifier).setAnimationSpeed,
    );
  }
}

class _HistoryViewSelector extends StatelessWidget {
  final String currentMode;
  final ValueChanged<String> onChanged;
  const _HistoryViewSelector({
    required this.currentMode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (context.isMornye) {
      // A row title over the segmented control, as the page's other choices.
      final labels = {
        'list': context.l10n.appearanceHistoryViewList,
        'grid': context.l10n.appearanceHistoryViewGrid,
      };
      if (MornyeSettingsForm.of(context)) {
        return SettingsSearchTarget(
          label: context.l10n.appearanceHistoryView,
          child: SettingsFormChoiceRow(
            title: context.l10n.appearanceHistoryView,
            labels: labels.values.toList(),
            selectedIndex: currentMode == 'list' ? 0 : 1,
            onChanged: (index) => onChanged(labels.keys.elementAt(index)),
          ),
        );
      }
      return SettingsSearchTarget(
        label: context.l10n.appearanceHistoryView,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.tokens.rowPaddingH,
            vertical: context.tokens.rowPaddingVCompact,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.appearanceHistoryView,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 12),
              MornyeSegmentedControl(
                labels: labels.values.toList(),
                selectedIndex: currentMode == 'list' ? 0 : 1,
                onChanged: (index) => onChanged(labels.keys.elementAt(index)),
                samplesBackdrop: false,
              ),
            ],
          ),
        ),
      );
    }
    final content = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, bottom: 8),
            child: Text(
              context.l10n.appearanceHistoryView,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SettingsSegmentedChoice<String>(
            selected: currentMode,
            onChanged: onChanged,
            semanticLabel: context.l10n.appearanceHistoryView,
            options: [
              SettingsSegmentOption(
                value: 'list',
                icon: Icons.view_list,
                label: context.l10n.appearanceHistoryViewList,
              ),
              SettingsSegmentOption(
                value: 'grid',
                icon: Icons.grid_view,
                label: context.l10n.appearanceHistoryViewGrid,
              ),
            ],
          ),
        ],
      ),
    );
    return SettingsSearchTarget(
      label: context.l10n.appearanceHistoryView,
      child: content,
    );
  }
}

class _LanguageSelector extends StatelessWidget {
  final String currentLocale;
  final ValueChanged<String> onChanged;
  const _LanguageSelector({
    required this.currentLocale,
    required this.onChanged,
  });

  String _getLanguageName(String code) {
    for (final lang in appLanguageChoices) {
      if (lang.$1 == code) return lang.$2;
    }
    return code;
  }

  @override
  Widget build(BuildContext context) {
    // The desktop Settings form lists the languages in a pop-up.
    if (MornyeSettingsForm.of(context)) {
      return SettingsChoiceItem<String>(
        icon: Icons.language,
        title: context.l10n.appearanceLanguage,
        selected: currentLocale,
        choices: [
          for (final lang in supportedLanguageChoices)
            AppChoice(lang.$1, lang.$3, lang.$2),
        ],
        onSelected: onChanged,
      );
    }
    // The shared row, so it lines up with the other Settings rows.
    return SettingsItem(
      icon: Icons.language,
      title: context.l10n.appearanceLanguage,
      subtitle: _getLanguageName(currentLocale),
      onTap: () => _showLanguagePicker(context),
      showDivider: false,
    );
  }

  void _showLanguagePicker(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    showAppScrollableBottomSheet<void>(
      context: context,
      title: context.l10n.appearanceLanguage,
      builder: (context, controller) => ListView.builder(
        controller: controller,
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: supportedLanguageChoices.length,
        itemBuilder: (context, index) {
          final lang = supportedLanguageChoices[index];
          final isSelected = currentLocale == lang.$1;
          return ConnectedGroupRow(
            index: index,
            count: supportedLanguageChoices.length,
            child: AppSheetOption(
              leading: AppIcon(
                lang.$3,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              title: Text(
                lang.$2,
                style: TextStyle(
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.onSurface,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              selected: isSelected,
              trailing: isSelected
                  ? AppIcon(Icons.check, color: colorScheme.primary)
                  : null,
              onTap: () {
                onChanged(lang.$1);
                Navigator.pop(context);
              },
            ),
          );
        },
      ),
    );
  }
}
