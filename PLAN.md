# Talon Implementation Plan & Release Status

## Phase 1: Card-Face Theme Switching Fix & SonarQube Cloud Onboarding — `v1.0.17` (2026-12-06)
- [x] Move Talon repository back to `/home/freecode/antigrav/Talon` and sync `main` with `origin/main` (`45d6c31`).
- [x] Root-cause why selecting a different card face did nothing (`build_deb.sh` omitted `bin/extract_gnome_theme.py` from `/usr/share/talon/bin/`, hardcoded workstation path broke on repo move, and `ensureThemeExtracted` silently returned `null` without checking `~/.cache/talon/themes/`).
- [x] Implement permanent fix across `GnomeCardThemeService`, `SettingsController`, `BoardScreen`, `TalonLogger`, `bin/extract_gnome_theme.py`, and `build_deb.sh` (`CP-Logging`, `CP-Readability-DRY`, `CP-DefensiveShellScripting`, `CP-PythonCleanCodeAndExceptionLogging`).
- [x] Clean C++17 GTK runner (`linux/runner/my_application.cc` per `CP-NativeRunnerCleanCode`), update `analysis_options.yaml`, untrack `packaging_output/` & `.flutter-plugins-dependencies` (`CP-GitTrackedArtifactAndBranchHygiene`), and enforce `flutter: ">=3.41.0"` (`CVE-2026-27704`).
- [x] Set `TaliskerMan_Talon` to **public** on SonarQube Cloud, add `.sonarcloud.properties` + secret-free `sonar-project.properties`, and update `README.md` with public SonarQube Cloud badges.
- [x] Regenerate and visually inspect `test/golden/` baselines on the current Flutter SDK and add card-face theme switching tests.
- [ ] Open Pull Request (`fix/card-face-switching-v1.0.17` -> `main`), review SonarQube Cloud PR analysis + AI CodeFix / Gitar, file any discovered issues in Jira `TAL`, and verify `TaliskerMan_Talon` returns green on SonarQube Cloud and `README.md`.
- [ ] Cut official GPG-signed Linux release `v1.0.17` in `~/NOBuilds/Talon-12-06-2026-1.0.17/` and publish GitHub Release `v1.0.17`.
