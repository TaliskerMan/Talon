import 'dart:convert';
import 'dart:io';

/// Service for discovering, extracting, and caching optional GNOME card deck themes
/// from gnome-cards-data (/usr/share/aisleriot/cards/).
///
/// Filters themes against a Quality Certification Gate so that only themes
/// rendering 100% crisp, sharp, full-card vector graphics are made available in Talon.
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class GnomeCardThemeService {
  GnomeCardThemeService._();

  static const String _gnomeCardsDir = '/usr/share/aisleriot/cards';

  /// Returns `true` if gnome-cards-data is installed on the system.
  static bool get isInstalled => Directory(_gnomeCardsDir).existsSync();

  /// Scans /usr/share/aisleriot/cards/ and queries python3 bin/extract_gnome_theme.py --list
  /// to return ONLY themes that pass Talon's 100% crisp rendering Quality Certification Gate.
  // Change Comment: Uses python3 --list to filter out non-compliant or blurry themes.
  static Future<List<String>> getAvailableThemes() async {
    final dir = Directory(_gnomeCardsDir);
    if (!dir.existsSync()) {
      return [];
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

      if (scriptPath != null) {
        final result = await Process.run('python3', [scriptPath, '--list']);
        if (result.exitCode == 0) {
          final data = jsonDecode(result.stdout.toString().trim()) as Map<String, dynamic>;
          if (data['status'] == 'ok' && data['themes'] is List) {
            final themesList = (data['themes'] as List).cast<String>();
            return themesList;
          }
        }
      }
    } catch (e) {
      // Fallback
    }

    try {
      final disqualified = {
        'neoclassical',
        'neoclassical_4_color',
        'anglo',
        'atlasnye',
        'atlasnye_skat',
        'atlasnye-skat',
        'l-&-h',
        'paris',
        'plastic',
        'tarot',
        'tango_nuevo',
        'tango-nuevo',
        'tigullio',
        'Атласные'
      };
      final themes = <String>{};
      await for (final entity in dir.list()) {
        if (entity is File) {
          final path = entity.path;
          if (path.endsWith('.svgz') || path.endsWith('.svg')) {
            final filename = entity.uri.pathSegments.last;
            final themeName = filename.substring(0, filename.lastIndexOf('.'));
            if (!themeName.startsWith('.') && !disqualified.contains(themeName)) {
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
      // Fallback
    }
    return null;
  }
}
