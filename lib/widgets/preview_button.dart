import 'package:flutter/widgets.dart';
import 'package:mornye/models/track.dart';

/// FetchF has no preview player, so there is no preview button.
class PreviewButton extends StatelessWidget {
  const PreviewButton({
    super.key,
    required this.track,
    this.size,
    this.dense = false,
  });

  final Track track;
  final double? size;
  final bool dense;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
