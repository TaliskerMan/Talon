import 'dart:convert';
import 'dart:io';

/// Service for discovering, extracting, and caching optional GNOME card deck themes
/// from gnome-cards-data (/usr/share/aisleriot/cards/).
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class GnomeCardThemeService {
  GnomeCardThemeService._();

  static const String _gnomeCardsDir = '/usr/share/aisleriot/cards';

  /// Returns `true` if gnome-cards-data is installed on the system.
  // Change Comment: Added availability check for gnome-cards-data package directory.
  static bool get isInstalled => Directory(_gnomeCardsDir).existsSync();

  /// Scans /usr/share/aisleriot/cards/ for available SVG/SVGZ themes.
  /// Returns a sorted list of theme names (e.g., ['anglo', 'paris', 'clubkarte']).
  // Change Comment: Scans system directory for installed GNOME card deck themes.
  static Future<List<String>> getAvailableThemes() async {
    final dir = Directory(_gnomeCardsDir);
    if (!dir.existsSync()) {
      return [];
    }

    try {
      final themes = <String>{};
      await for (final entity in dir.list()) {
        if (entity is File) {
          final path = entity.path;
          if (path.endsWith('.svgz') || path.endsWith('.svg')) {
            final filename = entity.uri.pathSegments.last;
            final themeName = filename.substring(0, filename.lastIndexOf('.'));
            if (!themeName.startsWith('.')) {
              themes.add(themeName);
            }
          }
        }
      }
      final sorted = themes.toList()..sort();
      return sorted;
    } catch (e) {
      return [];
    }
  }

  /// Extracts and caches the specified GNOME theme into local storage.
  /// Returns the directory path containing extracted PNGs, or null on failure.
  // Change Comment: Enhanced scriptPath resolution with absolute, working directory, and executable relative candidates.
  static Future<String?> ensureThemeExtracted(String themeName) async {
    if (themeName == 'default' || themeName.isEmpty) {
      return null;
    }

    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final scriptCandidates = [
        'bin/extract_gnome_theme.py',
        '${Directory.current.path}/bin/extract_gnome_theme.py',
        '/home/freecode/antigrav/Talon/bin/extract_gnome_theme.py',
        '/usr/share/talon/bin/extract_gnome_theme.py',
        '$exeDir/bin/extract_gnome_theme.py',
        '$exeDir/../bin/extract_gnome_theme.py',
      ];

      String? scriptPath;
      for (final path in scriptCandidates) {
        if (File(path).existsSync()) {
          scriptPath = path;
          break;
        }
      }

      scriptPath ??= 'bin/extract_gnome_theme.py';

      final result = await Process.run('python3', [scriptPath, themeName]);
      if (result.exitCode == 0) {
        final data = jsonDecode(result.stdout.toString().trim()) as Map<String, dynamic>;
        if (data['status'] == 'ok' && data['path'] != null) {
          return data['path'] as String;
        }
      }
    } catch (e) {
      // Fallback log / error silence
    }
    return null;
  }
}
