import 'package:flutter/material.dart';

import 'ui/board/board_screen.dart';
import 'ui/theme/card_assets.dart';

class TalonApp extends StatelessWidget {
  const TalonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Talon',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: Colors.green, brightness: Brightness.dark),
      home: const _AssetPreloader(child: BoardScreen()),
    );
  }
}

/// Precaches every card face + back before the board is shown, so there is
/// never a first-draw frame where an image is still decoding.
class _AssetPreloader extends StatefulWidget {
  final Widget child;
  const _AssetPreloader({required this.child});

  @override
  State<_AssetPreloader> createState() => _AssetPreloaderState();
}

class _AssetPreloaderState extends State<_AssetPreloader> {
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      CardAssets.precacheAll(context).then((_) {
        if (mounted) setState(() => _ready = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return widget.child;
  }
}
