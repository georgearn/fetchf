import 'package:material_ui/material_ui.dart';
import 'package:mornye/l10n/l10n.dart';
import 'package:mornye/theme/app_tokens.dart';
import 'package:mornye/theme/mornye_theme.dart';
import 'package:mornye/utils/adaptive_layout.dart';
import 'package:mornye/utils/desktop_platform.dart';
import 'package:mornye/widgets/app_icon.dart';
import 'package:mornye/widgets/expressive_button.dart';
import 'package:mornye/widgets/track_card.dart';

/// The start inset of a Live radio heading, in line with the row titles.
double radioHeadingInset(BuildContext context) =>
    connectedRunTitleInset + radioPageInset(context);

/// How far a Mornye computer moves the Radio tab's pages in, lining them up
/// with Home's columns as the reference app does.
double radioDesktopShift(BuildContext context) =>
    context.isMornye && isDesktopPlatform ? 14 : 0;

/// The list inset of the Radio tab's pages.
double radioPageInset(BuildContext context) =>
    wideListInset(context) + radioDesktopShift(context);

/// A section title of the Radio tab's pages. A link to the whole list is the
/// Show all button in Material and a chevron after the title in Mornye, as
/// on the album pages' shelves. [trailing] sits at the end of the row.
class RadioSectionHeading extends StatelessWidget {
  const RadioSectionHeading({
    super.key,
    required this.title,
    this.onShowAll,
    this.trailing,
    this.inset,
    this.first = false,
  });

  final String title;
  final VoidCallback? onShowAll;
  final Widget? trailing;

  /// Null lines the title up with the row titles; Podcasts gives its own.
  final double? inset;

  /// Right under the large title, which leaves room enough above it.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final mornye = context.isMornye;
    final inset = this.inset ?? radioHeadingInset(context);
    final heading = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      // Mornye sets these as Home sets its section titles.
      style: mornye
          ? theme.textTheme.titleMedium?.copyWith(
              color: colors.onSurface,
              fontSize: isDesktopPlatform ? 15 : null,
              fontWeight: FontWeight.w600,
            )
          : theme.textTheme.titleLarge?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.bold,
            ),
    );
    final onShowAll = this.onShowAll;
    Widget lead = Semantics(header: true, child: heading);
    Widget? end = trailing;
    if (onShowAll != null && mornye) {
      lead = Semantics(
        button: true,
        header: true,
        label: title,
        onTap: onShowAll,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onShowAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: isDesktopPlatform ? 1 : 4,
                children: [
                  Flexible(child: heading),
                  // On a computer the chevron spans the cap height.
                  AppIcon.adaptive(
                    Icons.chevron_right,
                    size: isDesktopPlatform ? 16 : 15,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (onShowAll != null) {
      end = ExpressiveButton(
        text: true,
        onPressed: onShowAll,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Text(
          context.l10n.searchShowAll,
          semanticsLabel: context.l10n.searchShowAllCategory(title),
        ),
      );
    }
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        inset,
        first ? 0 : context.tokens.gapXl,
        end == null ? inset : inset - 12,
        context.tokens.gapSm,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: lead,
              ),
            ),
            ?end,
          ],
        ),
      ),
    );
  }
}

/// Why the directory could not answer, in the listener's words.
