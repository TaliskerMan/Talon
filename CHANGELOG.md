# Changelog — Talon

All notable changes to Talon are documented in this file. This project adheres
to Semantic Versioning.

## [1.0.17] - 2026-12-06

### Fixed
- **GNOME Card-Face Theme Switching (`GnomeCardThemeService`, `SettingsController`, `BoardScreen`, `build_deb.sh`):**
  - Bundled `bin/extract_gnome_theme.py` into `/usr/share/talon/bin/extract_gnome_theme.py` inside the `.deb` package and declared Python Rsvg/Cairo runtime `Depends:` + `Recommends: gnome-cards-data` in `DEBIAN/control`.
  - Removed the hardcoded `/home/freecode/antigrav/Talon/...` script lookup path and added direct Dart cache verification (`~/.cache/talon/themes/<theme>/`) so already-extracted 53-card themes switch immediately.
  - Hardened `SettingsController.setCardTheme` to preserve the active theme if extraction fails, log failures to `~/.local/share/talon/logs/talon.log`, and surface a clear `SnackBar` in `BoardScreen` instead of silently staying on default cards.
  - Added checked radio indicator for the Default PNG Theme option in the Card Deck Theme menu.
- **Repository, SonarQube Cloud & Packaging Hygiene (`~/sarules`):**
  - Configured `.sonarcloud.properties` and secret-free `sonar-project.properties` for public SonarQube Cloud project `TaliskerMan_Talon` and added SonarQube Cloud quality/security/reliability/maintainability badges to `README.md`.
  - Untracked legacy `packaging_output/` and `.flutter-plugins-dependencies` artifacts (`CP-GitTrackedArtifactAndBranchHygiene`).
  - Cleaned `linux/runner/my_application.cc` (`CP-NativeRunnerCleanCode`), `bin/extract_gnome_theme.py` (`CP-PythonCleanCodeAndExceptionLogging`), `build_deb.sh` (`L-DEB-Packaging`, `L-Release`, `CP-DefensiveShellScripting`), and `analysis_options.yaml`.
  - Added unit/widget tests for card-face theme switching and refreshed golden baselines on the current Flutter SDK.

## [1.0.16] - 2026-10-24
- Optimized card movement responsiveness and released Linux `.deb` `v1.0.16`.
