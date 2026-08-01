# newsol — Flutter/Dart Klondike (aisleriot fork) — Design & Implementation Plan

## 0. Scope confirmation / assumptions

- **Game**: Klondike only, selectable **1-card draw** or **3-card draw**.
- **Auto-solve**: when the current game state is *fully determined* (every remaining
  card's position is knowable from face-up piles — i.e. the classic "this game is
  now winnable by auto-play" state), the app offers/executes automatic play to the
  foundations, same UX as aisleriot's right-click "auto play." I'm treating this as
  the target behavior rather than a general from-any-position Klondike solver
  (that's a much harder, sometimes-unsolvable search problem — see §5 for the
  stretch option if you actually want that).
- **Scoring**: `f(time_to_complete, cards_remaining_in_stock+waste_at_solve)`. Exact
  formula proposed in §6 — tell me if you have a specific formula in mind.
- **Bug to eliminate**: aisleriot's "invisible card" rendering bug, where a card's
  pixbuf/cairo surface fails to redraw after a move (usually a stale clip-region /
  z-order issue in `board.c`'s custom GtkWidget draw handler, sometimes surfaced by
  theme SVG cache misses). Rewriting the renderer as a proper Flutter widget tree
  with declarative positioning removes this whole class of bug — see §4.

---

## 1. What aisleriot actually is (for the port)

Aisleriot's architecture is relevant because the *game rules* are worth reusing
almost verbatim, even though nothing else is:

- **Rules engine**: each game (e.g. `klondike.scm`) is a Guile Scheme script that
  implements a small fixed API — `new-game`, `button-pressed`, `button-released`,
  `button-clicked`, `dealable?`, `droppable?`, `game-over`, `get-hint`,
  `get-options` (draw-count), `do-deal-next-cards`, etc. — operating on global
  Scheme variables representing piles (lists of card ints).
- **Card representation**: cards are encoded as a single integer
  `suit*13 + rank`, with helper macros for suit/rank/color. This scheme is compact
  and easy to port straight to a Dart `enum`/value class.
- **Renderer**: `board.c` + `card-theme.c` draw each pile via Cairo, using
  slot geometry (`set-lambda`) declared by the Scheme game file. The "invisible
  card" bug is a rendering/redraw defect in this C layer, not a rules-engine bug —
  which is good news, because it means the Scheme rule logic in `klondike.scm` is
  safe to port faithfully.
- **Scoring**: aisleriot's built-in Klondike score is standard casino scoring
  (points per card to foundation, minus time penalty after a threshold). You're
  asking for something different (time + cards-left-out), so we won't port that
  part — see §6.

**Practical implication**: the highest-value thing to pull from your existing
checkout is `klondike.scm`'s move-legality logic (what's droppable where, deal
rules for 1 vs 3 card draw, win-condition check). Everything else (rendering,
input handling, scoring, app shell) is a clean rewrite.

---

## 2. Target architecture

```
newsol/
├── lib/
│   ├── main.dart
│   ├── app.dart                      # MaterialApp, theming, routes
│   ├── engine/                       # Pure Dart, zero Flutter imports, 100% unit-testable
│   │   ├── card.dart                 # Card, Suit, Rank (immutable value types)
│   │   ├── pile.dart                 # Pile base + Stock/Waste/Foundation/Tableau
│   │   ├── klondike_rules.dart       # Legal-move logic (ported from klondike.scm)
│   │   ├── klondike_game.dart        # Game state machine: deal, draw, move, undo
│   │   ├── move.dart                 # Move record type (for undo + solver + replay)
│   │   ├── auto_player.dart          # Determinism check + auto-play sequencer (§5)
│   │   └── scoring.dart              # Score calculation (§6)
│   ├── state/
│   │   ├── game_controller.dart      # Riverpod StateNotifier wrapping KlondikeGame
│   │   ├── settings_controller.dart  # draw-count, theme, sound
│   │   └── stats_repository.dart     # local persistence (best times, win %)
│   ├── ui/
│   │   ├── board/
│   │   │   ├── board_screen.dart
│   │   │   ├── pile_widget.dart      # renders one pile using PositionedCard list
│   │   │   ├── positioned_card.dart  # AnimatedPositioned-driven single card
│   │   │   └── drag_layer.dart       # drag-and-drop overlay
│   │   ├── hud/
│   │   │   ├── timer_widget.dart
│   │   │   ├── score_widget.dart
│   │   │   └── auto_solve_banner.dart
│   │   ├── theme/
│   │   │   └── card_assets.dart      # SVG card faces (52 + backs), precached
│   │   └── dialogs/
│   │       ├── new_game_dialog.dart  # 1-draw / 3-draw picker
│   │       └── win_dialog.dart
│   └── persistence/
│       └── local_store.dart          # shared_preferences or sqlite for stats
├── test/
│   ├── engine/                       # rules, dealing, win-detection, auto_player
│   └── golden/                       # widget goldens for card rendering
├── assets/
│   └── cards/                        # vector card faces (SVG), MIT/CC0-licensed set
└── pubspec.yaml
```

### Why this split matters
`engine/` has no Flutter dependency at all. That's deliberate: it makes the rules
100% unit-testable without a widget test harness, makes the auto-solver trivial to
fuzz-test (run thousands of random deals headlessly), and means the rendering
rewrite in `ui/` can never leak state bugs back into game logic — which is exactly
the boundary aisleriot blurred (Scheme rules + C rendering shared mutable pile
state, which is part of how redraw bugs like the invisible-card issue happen).

---

## 3. Core data model

```dart
enum Suit { hearts, diamonds, clubs, spades }
enum Rank { ace, two, three, four, five, six, seven, eight, nine, ten, jack, queen, king }

class Card {
  final Suit suit;
  final Rank rank;
  final bool faceUp;
  const Card(this.suit, this.rank, {this.faceUp = false});
  bool get isRed => suit == Suit.hearts || suit == Suit.diamonds;
  Card flipped() => Card(suit, rank, faceUp: !faceUp);
}

abstract class Pile {
  final List<Card> cards;
  bool canAccept(Card top, List<Card> movingStack); // rule hook
}

class Tableau extends Pile { ... }   // 7 piles, alternating-color descending sequences
class Foundation extends Pile { ... } // 4 piles, same-suit ascending A→K
class Stock extends Pile { ... }      // face-down draw pile
class Waste extends Pile { ... }      // face-up drawn cards (1 or 3 visible per draw)
```

Everything is immutable-by-convention (new `Card`/list on every state change) so
the `GameController` can keep a full move history for undo/redo and for driving
the auto-solver's lookahead without mutating live state.

---

## 4. Fixing the invisible-card bug specifically

Root-causing your exact aisleriot instance would need the actual crash/repro, but
the class of bug is well-known in aisleriot: a card's cairo surface is drawn to a
stale clip rect after a `queue_draw` is issued for the wrong region (common after
rapid double-clicks, auto-play sequences, or window resizes), or the theme's SVG
rasterization cache returns a null/blank pixbuf for that card index under high
throughput. In a Flutter rewrite this is structurally avoided because:

1. **No manual redraw regions.** Every card is a Flutter `Widget` positioned via
   `AnimatedPositioned`/`Positioned` inside an `AnimatedSwitcher` or `Stack`. The
   framework diffs the widget tree and repaints affected layers itself — there's
   no equivalent of aisleriot's manual `gtk_widget_queue_draw_area` calls to get
   wrong.
2. **Card art is precached.** All 52 faces + back are loaded and decoded once at
   startup (`precacheImage`/`vector_graphics` precompile for SVGs) so there's no
   per-frame rasterization cache that can miss and return a blank surface.
3. **State→render is a pure function.** `PileWidget` takes an immutable `List<Card>`
   and builds cards from it every rebuild; there's no persistent mutable render
   state that can desync from game state (which is the actual mechanism behind
   "card is there but doesn't render").
4. Add a `test/golden/` suite that renders every pile configuration (empty,
   1 card, full 13-card cascade, mid-drag) so any future rendering regression is
   caught before merge instead of showing up as "sometimes a card is invisible."

---

## 5. Auto-solve design

Two tiers, build tier 1 first:

### Tier 1 — Deterministic auto-play (matches your stated requirement)
A position is **auto-completable** once every card still in play is either:
- already on a foundation, or
- face-up and its exact position is fixed (no more useful stock/waste decisions
  can change the outcome) — the standard conservative test aisleriot itself uses
  is simpler and sufficient: *all tableau cards are face-up*. Once that's true,
  every remaining card is visible and the game is provably solvable by repeatedly
  moving any legal top card to its foundation.

Algorithm (`auto_player.dart`):
```
bool isAutoCompletable(KlondikeGame g) =>
    g.tableaus.every((p) => p.cards.every((c) => c.faceUp));

Stream<Move> autoPlaySequence(KlondikeGame g) async* {
  while (!g.isWon) {
    final move = g.findAnyFoundationMove(); // waste → foundation, tableau tops → foundation
    if (move == null) break; // shouldn't happen once auto-completable, but guard anyway
    yield move;
    g = g.apply(move);
  }
}
```
UI: once `isAutoCompletable` flips true, show the `auto_solve_banner.dart` ("Auto
solve" button, like aisleriot's right-click), and animate the sequence at a
configurable speed (fast for judging replay, slow for satisfying watch-it-finish).

### Tier 2 (stretch, optional) — General solver from an arbitrary position
True Klondike solvability from an arbitrary mid-game state (including cards still
face-down in stock/tableau) is a much harder search problem — not all deals are
solvable, and full solving requires DFS/IDA* with transposition tables (this is
what dedicated solvers like *Solvitaire* do). If you want "tell me if this game
CAN be won and how" from any point, not just "finish it once it's trivially
determined," that's a separate, sizeable engine — flag it explicitly if you want
it in scope, since it changes the estimate meaningfully.

---

## 6. Scoring model

Proposed formula (tunable constants), computed only at a successful solve:

```
score = max(0, BASE - (elapsedSeconds * TIME_WEIGHT)) - (cardsLeftInStockAndWaste * CARD_PENALTY)
```

- `cardsLeftInStockAndWaste`: count of cards not yet on a foundation at the moment
  the game is auto-solved/completed — i.e. cards that never got played through
  before determinism kicked in. Cleaner term for what you described.
- Defaults to start tuning with: `BASE = 10000`, `TIME_WEIGHT = 10` (so a 3-minute
  solve costs 1800 pts), `CARD_PENALTY = 50`.
- Store per-game: `{drawMode, elapsedSeconds, cardsLeftOut, score, timestamp}` in
  `stats_repository.dart`, plus rolling best-time and best-score per draw mode.
- Draw-count matters for fairness — keep 1-draw and 3-draw leaderboards separate,
  since 1-draw is meaningfully easier to solve deterministically.

Let me know if you want a different weighting (e.g. pure time with cards-left as a
hard win/loss gate instead of a score deduction) — easy to swap in `scoring.dart`
since it's isolated from the engine.

---

## 7. Tech stack

- **State management**: Riverpod (`StateNotifier<KlondikeGame>`), matches typical
  Flutter-desktop patterns and keeps `engine/` framework-agnostic.
- **Card art**: vector (SVG) card set, rendered via `flutter_svg` or precompiled
  with `vector_graphics_compiler` for perf — avoids relying on aisleriot's GPL
  card theme art if you want a clean-room asset set; if you want to reuse
  aisleriot's actual SVG theme files, that's fine license-wise (GPL) but worth
  deciding deliberately since it affects your app's license.
- **Persistence**: `shared_preferences` for settings/best-times is enough for a
  single-user desktop tool; bump to `sqlite3` only if you want full game-history
  browsing later.
- **Platform target**: Linux desktop first (matches your Pop!_OS/dev setup),
  `flutter config --enable-linux-desktop` if not already on.

---

## 8. Implementation plan (phased)

**Phase 0 — Scaffold** (0.5 day)
- `flutter create newsol --platforms=linux`
- Wire up folder structure above, lint rules, `melos`/single-package is fine at
  this size (no need for a monorepo).

**Phase 1 — Engine** (2–3 days)
- Port `Card`/`Pile`/`KlondikeRules` from `klondike.scm` semantics.
- Deal, draw (1 & 3 card modes), move validation, undo stack, win detection.
- Full unit test suite in `test/engine/` — this is the highest-leverage phase,
  since UI and auto-solver both sit on top of it.

**Phase 2 — Rendering** (2–3 days)
- `PileWidget`/`PositionedCard`, drag-and-drop, card asset precaching.
- Golden tests per §4 to lock in "no invisible cards" as a regression gate.

**Phase 3 — Auto-solve (Tier 1)** (1 day)
- `isAutoCompletable` + `autoPlaySequence`, banner UI, animated playout.

**Phase 4 — Scoring & stats** (1 day)
- `scoring.dart`, `stats_repository.dart`, results dialog, best-time display.

**Phase 5 — Polish** (1–2 days)
- New-game dialog (draw mode picker), settings, sound (optional), app icon,
  `.desktop` launcher (you've already got a pattern for this from Antigravity).

**Total estimate**: ~7–10 working days for a solid single-developer build,
Tier 1 auto-solve only. Add Tier 2 solver as a separate follow-on estimate if
you decide you want it.

---

## 9. What I need from you to proceed precisely

Pick whichever's easiest:
- Upload `klondike.scm` (and `sol.scm`/`game.c` if you want the rendering bug
  root-caused rather than just architecturally avoided) here, or
- Point Claude Code at `~/antigrav/newsol` and `~/aisleriot` (or wherever your
  fork lives) locally and hand it this doc as the spec — it can read the real
  Scheme source, scaffold the `flutter create`, and start on Phase 1 directly
  against your actual dev environment (Pop!_OS, arm64, your existing Flutter
  toolchain).
