import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:talon/services/gnome_card_theme_service.dart';

void main() {
  test('GnomeCardThemeService extracts installed themes clubkarte, adler, minimum', () async {
    expect(GnomeCardThemeService.isInstalled, isTrue);
    final themes = await GnomeCardThemeService.getAvailableThemes();
    expect(themes, contains('clubkarte'));
    expect(themes, contains('adler'));
    expect(themes, contains('minimum'));

    for (final themeName in ['clubkarte', 'adler', 'minimum']) {
      final path = await GnomeCardThemeService.ensureThemeExtracted(themeName);
      expect(path, isNotNull);
      expect(Directory(path!).existsSync(), isTrue);
      expect(File('$path/back.png').existsSync(), isTrue);
      expect(File('$path/clubs_ace.png').existsSync(), isTrue);
    }
  });
}
