import 'package:flutter/material.dart';

/// Temporary stand-in for a feature screen not yet built in the current
/// milestone. Every usage should be replaced, not extended in place.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('$title — coming in a later milestone')),
    );
  }
}
