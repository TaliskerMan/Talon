// Change Comment (2026-12-06, v1.0.17, CP-ChangeComments / CP-Readability-DRY / CP-Logging):
// Fixed broken GNOME card-face theme switching:
// 1. Removed hardcoded developer workstation path (`/home/freecode/antigrav/Talon/...`)
//    and consolidated script lookup into `_resolveExtractorScript()` prioritizing
//    the installed bundle (`$exeDir/bin/extract_gnome_theme.py` and `/usr/share/talon/bin/`).
// 2. Added direct Dart cache verification (`findCachedThemeDirectory`) so themes with
//    all 53 PNGs already cached in `~/.cache/talon/themes/<theme>/` switch immediately.
// 3. Added theme-name validation (preventing path traversal) and local diagnostic logging
//    via `TalonLogger` instead of silently swallowing failures.

import 'dart:convert';
import 'dart:io';

import '../engine/card.dart';
import 'talon_logger.dart';

/// Service for discovering, extracting, and caching optional GNOME card deck themes
/// from gnome-cards-data (`/usr/share/aisleriot/cards/`).
///
/// Filters themes against a Quality Certification Gate so that only themes
/// rendering 100% crisp, sharp, full-card vector graphics are made available in Talon.
///
/// Copyright (c) 2026 Chuck Talk (chuck@nordheim.online).
/// Distributed under the GNU General Public License v3.0 (GPL-3.0-or-later).
class GnomeCardThemeService {
  GnomeCardThemeService._();

  static const String _gnomeCardsDir = '/usr/share/aisleriot/cards';
  static const String _extractorRelPath = 'bin/extract_gnome_theme.py';
  static const String _installedExtractorPath = '/usr/share/talon/bin/extract_gnome_theme.py';

  /// Themes explicitly disqualified from Talon's rendering quality gate.
  static const Set<String> _disqualifiedThemes = {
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
    'Атласные',
  };

  /// All 53 expected PNG filenames (52 card faces + `back.png`) for a complete theme cache.
  static final List<String> expectedCardFilenames = List.unmodifiable([
    for (final suit in Suit.values)
      for (final rank in Rank.values) '${suit.name}_${rank.name}.png',
    'back.png',
  ]);

  /// Returns `true` if `gnome-cards-data` is installed on the host system.
  static bool get isInstalled => Directory(_gnomeCardsDir).existsSync();

  /// Validates that [themeName] is a safe single-segment theme identifier
  /// without path separators, parent traversal (`..`), or control characters.
  static bool isValidThemeName(String themeName) {
    if (themeName.isEmpty || themeName == '.' || themeName == '..') {
      return false;
    }
    if (themeName.contains('/') ||
        themeName.contains('\\') ||
        themeName.contains('..') ||
        themeName.contains('\x00')) {
      return false;
    }
    return true;
  }

  /// Resolves the local cache root directory (`XDG_CACHE_HOME` or `~/.cache`).
  static String resolveCacheRoot({String? cacheRootOverride}) {
    if (cacheRootOverride != null && cacheRootOverride.isNotEmpty) {
      return cacheRootOverride;
    }
    final xdgCache = Platform.environment['XDG_CACHE_HOME'];
    if (xdgCache != null && xdgCache.isNotEmpty) {
      return xdgCache;
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return '$home/.cache';
    }
    return Directory.systemTemp.path;
  }

  /// Checks whether all 53 PNG card images for [themeName] are already cached on disk.
  ///
  /// Returns the cached theme directory path when complete, or `null` if extraction
  /// is still needed.
  static String? findCachedThemeDirectory(
    String themeName, {
    String? cacheRootOverride,
  }) {
    if (!isValidThemeName(themeName) || themeName == 'default') {
      return null;
    }
    final cacheRoot = resolveCacheRoot(cacheRootOverride: cacheRootOverride);
    final themeDir = Directory('$cacheRoot/talon/themes/$themeName');
    if (!themeDir.existsSync()) {
      return null;
    }
    for (final filename in expectedCardFilenames) {
      final file = File('${themeDir.path}/$filename');
      if (!file.existsSync() || file.lengthSync() == 0) {
        return null;
      }
    }
    return themeDir.path;
  }

  /// Locates `extract_gnome_theme.py` across the installed bundle and workspace paths.
  static String? _resolveExtractorScript({String? scriptOverride}) {
    if (scriptOverride != null && scriptOverride.isNotEmpty) {
      return File(scriptOverride).existsSync() ? scriptOverride : null;
    }

    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = [
      '$exeDir/$_extractorRelPath',
      '$exeDir/../$_extractorRelPath',
      _installedExtractorPath,
      _extractorRelPath,
      '${Directory.current.path}/$_extractorRelPath',
    ];

    for (final path in candidates) {
      if (File(path).existsSync()) {
        return path;
      }
    }
    return null;
  }

  /// Scans `/usr/share/aisleriot/cards/` and queries `extract_gnome_theme.py --list`
  /// to return ONLY themes that pass Talon's 100% crisp rendering Quality Certification Gate.
  static Future<List<String>> getAvailableThemes({String? scriptOverride}) async {
    final dir = Directory(_gnomeCardsDir);
    if (!dir.existsSync()) {
      return [];
    }

    final scriptPath = _resolveExtractorScript(scriptOverride: scriptOverride);
    if (scriptPath != null) {
      try {
        final result = await Process.run('python3', [scriptPath, '--list']);
        if (result.exitCode == 0) {
          final data = jsonDecode(result.stdout.toString().trim()) as Map<String, dynamic>;
          if (data['status'] == 'ok' && data['themes'] is List) {
            return (data['themes'] as List).cast<String>();
          }
        } else {
          TalonLogger.warn(
            'Theme list helper exited ${result.exitCode}: ${result.stderr.toString().trim()}',
          );
        }
      } on Object catch (error) {
        TalonLogger.warn('Failed to query extract_gnome_theme.py --list: $error');
      }
    } else {
      TalonLogger.warn('extract_gnome_theme.py not found; falling back to directory scan.');
    }

    return _scanThemesFallback(dir);
  }

  /// Fallback directory listing used only when the Python certification helper
  /// cannot be executed.
  static Future<List<String>> _scanThemesFallback(Directory dir) async {
    try {
      final themes = <String>{};
      await for (final entity in dir.list()) {
        if (entity is File) {
          final path = entity.path;
          if (path.endsWith('.svgz') || path.endsWith('.svg')) {
            final filename = entity.uri.pathSegments.last;
            final themeName = filename.substring(0, filename.lastIndexOf('.'));
            if (!themeName.startsWith('.') &&
                isValidThemeName(themeName) &&
                !_disqualifiedThemes.contains(themeName)) {
              themes.add(themeName);
            }
          }
        }
      }
      return themes.toList()..sort();
    } on Object catch (error) {
      TalonLogger.error('Fallback GNOME theme scan failed: $error');
      return [];
    }
  }

  /// Extracts and caches the specified GNOME theme into local storage.
  ///
  /// Checks the local PNG cache first for instant switching, then invokes
  /// `extract_gnome_theme.py` if extraction is required. Returns the directory
  /// path containing all 53 extracted PNGs, or `null` on failure.
  static Future<String?> ensureThemeExtracted(
    String themeName, {
    String? cacheRootOverride,
    String? scriptOverride,
  }) async {
    if (themeName == 'default' || themeName.isEmpty) {
      return null;
    }
    if (!isValidThemeName(themeName)) {
      TalonLogger.warn('Rejected invalid card theme name: "$themeName"');
      return null;
    }

    // Fast path: use verified local PNG cache directly if all 53 cards already exist.
    final cachedPath = findCachedThemeDirectory(
      themeName,
      cacheRootOverride: cacheRootOverride,
    );
    if (cachedPath != null) {
      TalonLogger.info('Loaded cached GNOME card theme "$themeName" from $cachedPath');
      return cachedPath;
    }

    final scriptPath = _resolveExtractorScript(scriptOverride: scriptOverride);
    if (scriptPath == null) {
      TalonLogger.error(
        'Cannot extract GNOME theme "$themeName": extract_gnome_theme.py not found '
        'relative to ${Platform.resolvedExecutable} or $_installedExtractorPath.',
      );
      return null;
    }

    try {
      final cacheRoot = resolveCacheRoot(cacheRootOverride: cacheRootOverride);
      final targetDir = '$cacheRoot/talon/themes/$themeName';
      final result = await Process.run('python3', [scriptPath, themeName, targetDir]);
      if (result.exitCode != 0) {
        TalonLogger.error(
          'Theme extractor exited ${result.exitCode} for "$themeName": '
          '${result.stderr.toString().trim()}',
        );
        return null;
      }

      final output = result.stdout.toString().trim();
      final data = jsonDecode(output) as Map<String, dynamic>;
      if (data['status'] == 'ok' && data['path'] is String) {
        final extractedPath = data['path'] as String;
        if (Directory(extractedPath).existsSync()) {
          TalonLogger.info('Extracted GNOME card theme "$themeName" to $extractedPath');
          return extractedPath;
        }
      }
      TalonLogger.error(
        'Theme extraction reported error for "$themeName": ${data['message'] ?? output}',
      );
    } on Object catch (error) {
      TalonLogger.error('Exception extracting GNOME card theme "$themeName": $error');
    }
    return null;
  }
}
