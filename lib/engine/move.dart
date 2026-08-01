enum PileKind { stock, waste, foundation, tableau }

/// Addresses one pile in a [KlondikeGame]. `index` is meaningless for
/// stock/waste (always 0) and selects among the 4 foundations or 7
/// tableaus otherwise.
class PileRef {
  final PileKind kind;
  final int index;

  const PileRef(this.kind, [this.index = 0]);

  static const stock = PileRef(PileKind.stock);
  static const waste = PileRef(PileKind.waste);
  static PileRef foundation(int i) => PileRef(PileKind.foundation, i);
  static PileRef tableau(int i) => PileRef(PileKind.tableau, i);

  @override
  bool operator ==(Object other) =>
      other is PileRef && other.kind == kind && other.index == index;

  @override
  int get hashCode => Object.hash(kind, index);

  @override
  String toString() => switch (kind) {
        PileKind.stock => 'stock',
        PileKind.waste => 'waste',
        PileKind.foundation => 'foundation[$index]',
        PileKind.tableau => 'tableau[$index]',
      };
}

/// A single, already-validated card move: move the top [count] cards of
/// [from] onto [to]. `count` is always 1 for waste/foundation sources.
class Move {
  final PileRef from;
  final PileRef to;
  final int count;

  const Move({required this.from, required this.to, this.count = 1});

  @override
  String toString() => 'Move($from -> $to, count=$count)';
}
