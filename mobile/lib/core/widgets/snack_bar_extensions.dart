import 'dart:async';

import 'package:flutter/material.dart';

extension SnackBarContext on BuildContext {
  /// Shows [message] in a toast pinned to the top of the screen,
  /// replacing any toast that's currently showing. Every message in the
  /// app funnels through this one extension, and a bottom-anchored
  /// SnackBar can end up hidden behind fixed bottom controls (e.g. live
  /// scoring's action grid) or the keyboard — an overlay entry pinned to
  /// the top is always visible instead.
  void showSnack(String message) {
    _TopToast.show(this, message);
  }
}

class _TopToast {
  static OverlayEntry? _current;
  static Timer? _timer;

  static void show(BuildContext context, String message) {
    _current?.remove();
    _timer?.cancel();

    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry entry;
    entry = OverlayEntry(builder: (context) => _TopToastWidget(message: message));
    _current = entry;
    overlay.insert(entry);

    _timer = Timer(const Duration(seconds: 4), () {
      if (_current == entry) {
        entry.remove();
        _current = null;
      }
    });
  }
}

class _TopToastWidget extends StatefulWidget {
  const _TopToastWidget({required this.message});
  final String message;

  @override
  State<_TopToastWidget> createState() => _TopToastWidgetState();
}

class _TopToastWidgetState extends State<_TopToastWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..forward();
  late final Animation<Offset> _offset = Tween(
    begin: const Offset(0, -1),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        child: SlideTransition(
          position: _offset,
          child: FadeTransition(
            opacity: _controller,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Material(
                color: theme.colorScheme.inverseSurface,
                borderRadius: BorderRadius.circular(8),
                elevation: 6,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Text(
                    widget.message,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onInverseSurface),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
