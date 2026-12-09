import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mornye/models/track.dart';

/// FetchF has no player, so no song ever plays from here. False tells the
/// caller no local copy was played, which leaves it to queue the download.
Future<bool> playLocalIfAvailable(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  List<Track>? queue,
  int queueIndex = 0,
}) async => false;
