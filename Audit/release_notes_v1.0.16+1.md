# Talon v1.0.16+1

Official release of **Talon** (Modernized Klondike Solitaire for Linux & macOS).

This release introduces comprehensive performance and interaction optimizations resolving card movement sluggishness, drop target bounce-backs, and double-click unresponsiveness.

## Highlights & Enhancements
- **Reliable Desktop Double-Click Detection**: Re-engineered card pointer handling in `PositionedCard` using raw pointer timestamp tracking (`<= 350ms`) to eliminate gesture arena cancellation between desktop mouse micro-movements and drag recognizers.
- **Intelligent Auto-Move to Tableau & Foundation**: Upgraded `GameController.doubleClick` and added `KlondikeRules.autoTableauTarget` to prioritize foundation moves first, and intelligently fall back to valid tableau stacks (prioritizing non-empty piles, moving Kings to empty slots to reveal hidden cards).
- **Multi-Card Run Double-Clicking**: Double-clicking any face-up card in an exposed run now automatically moves the entire descending sequence to an eligible tableau stack.
- **Generous Drop Targets & Translucent Hit Testing**: Expanded tableau drop targets across the full column height with `HitTestBehavior.translucent` in `TableauPileView` and `BoardScreen`, eliminating frustrating bounce-backs when dropping cards into short or empty columns.
- **Frame-Time Disk I/O Elimination**: Added an in-memory `_providerCache` to `CardAssets.imageProvider` with eviction hooks in `SettingsController.setCardTheme`, preventing repeated synchronous `File.existsSync()` filesystem calls during rendering frames.
- **Repaint Isolation**: Added `RepaintBoundary` wrappers to card faces and drag feedback stacks, isolating card textures from repainting during 60/120fps mouse movements.
- **Auto-Incremented Version Tracking**: Updated app version to `1.0.16+1` across `pubspec.yaml` and the About dialog per `CP-AutoIncrement`.

## Security & Supply Chain Verification
- **Dart Analyzer (`flutter analyze`)**: 0 issues found across all packages and engine files.
- **Unit & State Test Suites (`flutter test`)**: 35/35 tests passed cleanly (including 7 new unit tests for `autoTableauTarget` and `GameController.doubleClick`).
- **Trivy Filesystem Sweep**: 0 vulnerabilities, 0 secrets detected.
- **Grype SBOM Sweep**: Verified against vulnerability databases.
- **Software Bill of Materials (SBOM)**: CycloneDX JSON manifest generated via Syft.

## Official Linux Release Artifacts (L-DEB-Packaging, L-Release)
- `talon_1.0.16_amd64.deb` (Official 64-bit Debian release package)
- `talon_1.0.16_amd64.deb.asc` (GPG detached signature by Chuck Talk <chuck@nordheim.online>)
- `talon_1.0.16_amd64.deb.sha512` (SHA-512 checksum)
- `pubkey.asc` (Public GPG key for detached signature verification)
- `sbom.json` / `SBOM-Linux.json` (CycloneDX Software Bill of Materials)
- `talon_source.tar.gz` (Complete source code archive)

### SHA-512 Checksum
```text
9a55304272d66d1c1227237b3d40cfc102cee9a2773e26a05c648989b9a9451010ac3410b070070dde298d549effe880457f3d6af7acbadbcb1ff980a13d13df  talon_1.0.16_amd64.deb
```
