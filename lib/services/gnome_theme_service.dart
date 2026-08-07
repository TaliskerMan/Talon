import 'dart:io';
import 'package:flutter/foundation.dart';

class GnomeThemeInfo {
  final String key;
  final String displayName;
  final bool isInstalled;

  const GnomeThemeInfo({
    required this.key,
    required this.displayName,
    required this.isInstalled,
  });
}

class GnomeThemeService {
  GnomeThemeService._();

  static const List<String> supportedThemes = [
    'XSkat',
    'adler',
    'anglo_poker',
    'clubkarte',
    'guyenne-classic',
    'minimum',
    'minimum_dark',
    'mittelalter',
    'pixelangelo',
    'simplistic',
    'swiss-XVII',
  ];

  static final String _systemCardsPath = () {
    const primary = '/usr/share/aisleriot/cards/';
    const secondary = '/usr/share/card-games/';
    if (Directory(primary).existsSync()) return primary;
    if (Directory(secondary).existsSync()) return secondary;
    return primary;
  }();

  static String get userCacheDir {
    final home = Platform.environment['HOME'] ?? '/home/freecode';
    return '$home/.cache/talon/themes';
  }

  static List<GnomeThemeInfo> getAvailableThemes() {
    final List<GnomeThemeInfo> themes = [];
    final systemDir = Directory(_systemCardsPath);
    final exists = systemDir.existsSync();

    for (final themeKey in supportedThemes) {
      final svgzFile = File('$_systemCardsPath$themeKey.svgz');
      final svgFile = File('$_systemCardsPath$themeKey.svg');
      final isInstalled = exists && (svgzFile.existsSync() || svgFile.existsSync());
      themes.add(GnomeThemeInfo(
        key: themeKey,
        displayName: 'GNOME: $themeKey',
        isInstalled: isInstalled,
      ));
    }
    return themes;
  }

  static bool isThemeCached(String themeKey) {
    if (themeKey == 'default') return true;
    final themeDir = Directory('$userCacheDir/$themeKey');
    if (!themeDir.existsSync()) return false;

    const suits = ['clubs', 'diamonds', 'hearts', 'spades'];
    const ranks = [
      'ace',
      'two',
      'three',
      'four',
      'five',
      'six',
      'seven',
      'eight',
      'nine',
      'ten',
      'jack',
      'queen',
      'king'
    ];

    final backFile = File('$userCacheDir/$themeKey/back.png');
    if (!backFile.existsSync() || backFile.lengthSync() == 0) return false;

    for (final s in suits) {
      for (final r in ranks) {
        final f = File('$userCacheDir/$themeKey/${s}_$r.png');
        if (!f.existsSync() || f.lengthSync() == 0) return false;
      }
    }
    return true;
  }

  static Future<bool> ensureThemeExtracted(String themeKey) async {
    if (themeKey == 'default') return true;
    if (isThemeCached(themeKey)) return true;

    final themeDir = Directory('$userCacheDir/$themeKey');
    await themeDir.create(recursive: true);

    String sourceFile = '$_systemCardsPath$themeKey.svgz';
    if (!File(sourceFile).existsSync()) {
      sourceFile = '$_systemCardsPath$themeKey.svg';
    }
    if (!File(sourceFile).existsSync()) {
      return false;
    }

    try {
      final script = '''
import subprocess, os
from concurrent.futures import ThreadPoolExecutor

out_dir = "${themeDir.path}"
os.makedirs(out_dir, exist_ok=True)
source_file = "$sourceFile"

suits = [('clubs', 'club'), ('diamonds', 'diamond'), ('hearts', 'heart'), ('spades', 'spade')]
ranks = [('ace', '1'), ('two', '2'), ('three', '3'), ('four', '4'), ('five', '5'), ('six', '6'), ('seven', '7'), ('eight', '8'), ('nine', '9'), ('ten', '10'), ('jack', 'jack'), ('queen', 'queen'), ('king', 'king')]

jobs = []
for talon_suit, gnome_suit in suits:
    for talon_rank, gnome_rank in ranks:
        jobs.append((f"{gnome_suit}_{gnome_rank}", f"{out_dir}/{talon_suit}_{talon_rank}.png"))
jobs.append(("back", f"{out_dir}/back.png"))

def run_job(j):
    gnome_id, out_path = j
    if not os.path.exists(out_path) or os.path.getsize(out_path) == 0:
        subprocess.run(['inkscape', f'--export-id={gnome_id}', '--export-id-only', f'--export-filename={out_path}', source_file], capture_output=True)

with ThreadPoolExecutor(max_workers=8) as ex:
    list(ex.map(run_job, jobs))
''';

      final result = await Process.run('python3', ['-c', script]);
      if (result.exitCode == 0 && isThemeCached(themeKey)) {
        return true;
      }
    } catch (e) {
      if (kDebugMode) print('Theme extraction error: $e');
    }
    return false;
  }

  static String getCardImagePath(String themeKey, String assetKey, bool faceUp) {
    if (themeKey == 'default') {
      return faceUp ? 'assets/cards/$assetKey.png' : 'assets/cards/back.png';
    }
    final path = faceUp
        ? '$userCacheDir/$themeKey/$assetKey.png'
        : '$userCacheDir/$themeKey/back.png';
    if (File(path).existsSync()) {
      return path;
    }
    return faceUp ? 'assets/cards/$assetKey.png' : 'assets/cards/back.png';
  }
}
