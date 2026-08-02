import 'package:flutter/material.dart';

extension SnackBarContext on BuildContext {
  /// Shows [message] in a SnackBar, clearing any snackbar that's
  /// currently showing or queued first. Plain `showSnackBar` queues
  /// instead of replacing, so firing two in quick succession (e.g. an
  /// error immediately followed by a success message on retry) leaves a
  /// stale one still visible/queued after the new one is triggered.
  void showSnack(String message) {
    ScaffoldMessenger.of(this)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
