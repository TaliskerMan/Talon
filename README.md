# newsol

A modernized Klondike solitaire, rewritten in Flutter from an
[aisleriot](https://gitlab.gnome.org/GNOME/aisleriot) fork. Move legality is
ported faithfully from aisleriot's `klondike.scm`; the rendering layer is a
clean-room Flutter rewrite (see `newsol-design-plan.md` for the full
rationale, notably §4 on why this structurally avoids aisleriot's
"invisible card" redraw bug).

## Layout

- `lib/engine/` — pure Dart game rules (cards, piles, moves, auto-solve,
  scoring). No Flutter imports; fully unit-testable.
- `lib/state/` — Riverpod controllers wrapping the engine (game state,
  settings, stats).
- `lib/ui/` — the board, piles, drag-and-drop, HUD, and dialogs.
- `lib/persistence/`, `lib/audio/` — shared_preferences and sound-effect
  wrappers.
- `assets/cards/` — card faces extracted from aisleriot's `anglo` SVG theme
  (GPL-3.0-or-later, see `COPYING.GPL3`); `assets/sounds/` similarly.

## Running

```
flutter run -d linux   # or: flutter run -d chrome / -d web-server
```

## Testing

```
flutter test
```

`test/engine/` covers game rules, dealing, move legality, auto-solve, and
scoring. `test/golden/` locks in pile rendering (empty/single/full-cascade/
mid-drag) as a pixel-level regression gate.
