import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'gpl3_text.dart';

/// Displays the About & Legal information dialog for Talon.
///
/// Features side-by-side iconography matching SysdSafe style (Talon app icon
/// next to the Nordheim Online logo), hyperlinked to https://nordheim.online,
/// copyright and maintainer details for Chuck Talk, original aisleriot fork
/// attribution, and scrollable GNU GPL v3 license text.
Future<void> showTalonAboutDialog(BuildContext context) async {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => const _TalonAboutDialogContent(),
  );
}

class _TalonAboutDialogContent extends StatefulWidget {
  const _TalonAboutDialogContent();

  @override
  State<_TalonAboutDialogContent> createState() => _TalonAboutDialogContentState();
}

class _TalonAboutDialogContentState extends State<_TalonAboutDialogContent> {
  String _licenseText = kGpl3FullText;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadLicense();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLicense() async {
    try {
      final candidates = [
        '/usr/share/talon/COPYING.GPL3',
        '/usr/share/doc/talon/copyright',
        'COPYING.GPL3',
        'LICENSE',
        'COPYING'
      ];
      for (final name in candidates) {
        final file = File(name);
        if (await file.exists()) {
          final text = await file.readAsString();
          if (mounted) {
            setState(() {
              _licenseText = text;
            });
          }
          return;
        }
      }
      if (mounted) {
        setState(() {
          _licenseText = kGpl3FullText;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _licenseText = kGpl3FullText;
        });
      }
    }
  }

  Future<void> _openNordheimUrl() async {
    final uri = Uri.parse('https://nordheim.online');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      title: Row(
        children: [
          Image.asset('assets/talon.png', height: 36, errorBuilder: (context, error, stackTrace) => const Icon(Icons.style, size: 36)),
          const SizedBox(width: 12),
          const Text('About Talon', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: 650,
        height: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Talon — Modernized Klondike Solitaire',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            // Change Comment: Updated version display to 1.0.16 matching release auto-increment per CP-AutoIncrement.
            Text(
              'Version 1.0.16',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            // Side-by-side iconography block (SysdSafe style)
            Card(
              elevation: 0,
              color: isDark ? Colors.white10 : Colors.grey.shade100,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Copyright © 2026 Chuck Talk',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text('A Nordheim Online product'),
                          Text(
                            'chuck@nordheim.online',
                            style: TextStyle(fontStyle: FontStyle.italic, color: Colors.blueAccent),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Image.asset(
                      'assets/talon.png',
                      height: 54,
                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.style, size: 54),
                    ),
                    const SizedBox(width: 12),
                    Tooltip(
                      message: 'Visit https://nordheim.online',
                      child: InkWell(
                        onTap: _openNordheimUrl,
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/noln.png',
                          height: 54,
                          errorBuilder: (context, error, stackTrace) => const Icon(Icons.open_in_new, size: 54),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Fork Attribution & History:',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Talon is a modernized Flutter fork of aisleriot (GNOME Solitaire project, originally copyright © Jonathan Blandford and GNOME contributors).\n'
              'Modified and refactored by Chuck Talk to eliminate legacy rendering defects (invisible card redrawn glitches), update card draw mechanics, and optimize state determinism.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
            ),
            const SizedBox(height: 12),
            Text(
              'License: GNU General Public License v3.0 (GPL-3.0-or-later)',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black26 : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isDark ? Colors.white12 : Colors.grey.shade300),
                ),
                child: Scrollbar(
                  thumbVisibility: true,
                  controller: _scrollController,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: SelectableText(
                      _licenseText,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
