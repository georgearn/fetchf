import 'package:flutter/widgets.dart';

/// Lets a choice in a sheet show before the sheet closes. Mornye waits for
/// the chosen row's mark to settle in its refreshed Material style; FetchF
/// doesn't have that style, so [settleThen] runs at once.
mixin SheetChoiceSettle<T extends StatefulWidget> on State<T>, TickerProvider {
  /// Whether a choice is showing before the sheet closes.
  bool get choiceSettling => false;

  /// Runs [done] at once; [show] is only for the waiting style.
  void settleThen(VoidCallback done, {VoidCallback? show}) => done();
}
