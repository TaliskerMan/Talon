# Talon

**Talon** (`v1.0.17`) is a modernized Klondike solitaire desktop game for **Linux**, rewritten in Flutter as a fork of [aisleriot](https://gitlab.gnome.org/GNOME/aisleriot). Move legality is ported faithfully from aisleriot's `klondike.scm`, while the Flutter rendering layer eliminates legacy invisible-card redraw defects and supports optional GNOME card deck themes from `gnome-cards-data`.

---

<p align="center">
  <a href="https://sonarcloud.io/summary/new_code?id=TaliskerMan_Talon"><img src="https://sonarcloud.io/api/project_badges/measure?project=TaliskerMan_Talon&metric=alert_status" alt="Quality Gate Status"></a>
  <a href="https://sonarcloud.io/summary/new_code?id=TaliskerMan_Talon&metric=security_rating"><img src="https://sonarcloud.io/api/project_badges/measure?project=TaliskerMan_Talon&metric=security_rating" alt="Security Rating"></a>
  <a href="https://sonarcloud.io/summary/new_code?id=TaliskerMan_Talon&metric=reliability_rating"><img src="https://sonarcloud.io/api/project_badges/measure?project=TaliskerMan_Talon&metric=reliability_rating" alt="Reliability Rating"></a>
  <a href="https://sonarcloud.io/summary/new_code?id=TaliskerMan_Talon&metric=sqale_rating"><img src="https://sonarcloud.io/api/project_badges/measure?project=TaliskerMan_Talon&metric=sqale_rating" alt="Maintainability Rating"></a>
</p>

## Core Features

- **Authentic Klondike Gameplay:** Draw-1 and Draw-3 modes, undo history, double-click auto-move for single cards and multi-card runs, auto-solve completion banner, sound effects, and local score/timer tracking.
- **Dynamic Card Scaling:** Scale cards from `25%` to `150%` via toolbar controls or `Ctrl+=` / `Ctrl+-` for everything from compact laptops to large high-resolution monitors.
- **Custom GNOME Card Deck Themes:** Switch card faces and backs from the toolbar theme picker between the built-in Default PNG deck and any certified `gnome-cards-data` theme installed in `/usr/share/aisleriot/cards/` (cached locally in `~/.cache/talon/themes/`).
- **Local Diagnostic Logging:** Writes owner-only (`0600`), 1 MiB rotated operational logs to `~/.local/share/talon/logs/talon.log`.

---

## Linux Installation (64-bit Debian / Ubuntu / Pop!_OS)

Download `talon_1.0.17_amd64.deb`, `talon_1.0.17_amd64.deb.sha512`, `talon_1.0.17_amd64.deb.asc`, and `chuck_pubkey.asc` from [GitHub Releases](https://github.com/TaliskerMan/Talon/releases/latest), verify the SHA-512 checksum and GPG detached signature, and install via `apt`:

```bash
sha512sum -c talon_1.0.17_amd64.deb.sha512
gpg --import chuck_pubkey.asc
gpg --verify talon_1.0.17_amd64.deb.asc talon_1.0.17_amd64.deb
sudo apt install ./talon_1.0.17_amd64.deb
```

Optional: install `gnome-cards-data` (`sudo apt install gnome-cards-data`) to unlock additional GNOME card deck themes in the toolbar theme picker.

---

## Architecture & Development

- `lib/engine/` — Pure Dart game rules (cards, piles, moves, auto-solve, scoring). No Flutter imports; fully unit-testable.
- `lib/state/` — Riverpod controllers wrapping game state, persisted settings, and statistics.
- `lib/services/` — GNOME card theme discovery/extraction (`GnomeCardThemeService`) and owner-only local diagnostic logging (`TalonLogger`).
- `lib/ui/` — Board layout, piles, drag-and-drop, HUD, and About/License dialogs.
- `bin/extract_gnome_theme.py` — Bundled Rsvg/Cairo card deck extractor with strict 53-card rendering certification.

```bash
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run -d linux
```

---

## Author, Fork Attribution & License

- **Original Project:** Forked from [aisleriot](https://gitlab.gnome.org/GNOME/aisleriot) (GNOME Solitaire, copyright © Jonathan Blandford and GNOME contributors). Default `assets/cards/` and `assets/sounds/` are derived from aisleriot under GNU GPL-3.0-or-later.
- **Talon Fork & Maintainer:** Copyright © 2026 Chuck Talk (`chuck@nordheim.online`), Nordheim Online, LLC ([nordheim.online/talon](https://nordheim.online/talon/)).
- **License:** **GNU General Public License v3.0 or later (GPL-3.0-or-later)** — see [COPYING.GPL3](COPYING.GPL3) and [LICENSE](LICENSE).

Source: https://github.com/TaliskerMan/Talon
