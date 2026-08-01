import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/klondike_game.dart';
import '../persistence/local_store.dart';
import 'settings_controller.dart';

class GameResult {
  final DrawMode drawMode;
  final int elapsedSeconds;
  final int cardsLeftOut;
  final int score;
  final DateTime timestamp;

  const GameResult({
    required this.drawMode,
    required this.elapsedSeconds,
    required this.cardsLeftOut,
    required this.score,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'elapsedSeconds': elapsedSeconds,
        'cardsLeftOut': cardsLeftOut,
        'score': score,
        'timestamp': timestamp.toIso8601String(),
      };

  factory GameResult.fromJson(DrawMode drawMode, Map<String, dynamic> json) => GameResult(
        drawMode: drawMode,
        elapsedSeconds: json['elapsedSeconds'] as int,
        cardsLeftOut: json['cardsLeftOut'] as int,
        score: json['score'] as int,
        timestamp: DateTime.parse(json['timestamp'] as String),
      );
}

/// Per-draw-mode results and win-rate tracking. Draw-1 and draw-3 are kept
/// as separate leaderboards since draw-1 is meaningfully easier to solve.
class StatsRepository {
  final LocalStore _store;
  StatsRepository(this._store);

  String _resultsKey(DrawMode mode) => 'stats.results.${mode.name}';
  String _startedKey(DrawMode mode) => 'stats.started.${mode.name}';

  Future<List<GameResult>> resultsFor(DrawMode mode) async {
    final raw = await _store.getString(_resultsKey(mode));
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return list.map((json) => GameResult.fromJson(mode, json)).toList();
  }

  Future<void> recordWin(GameResult result) async {
    final list = await resultsFor(result.drawMode);
    list.add(result);
    await _store.setString(
      _resultsKey(result.drawMode),
      jsonEncode(list.map((r) => r.toJson()).toList()),
    );
  }

  Future<void> recordGameStarted(DrawMode mode) async {
    final current = await _store.getInt(_startedKey(mode)) ?? 0;
    await _store.setInt(_startedKey(mode), current + 1);
  }

  Future<int> gamesStarted(DrawMode mode) async => await _store.getInt(_startedKey(mode)) ?? 0;

  Future<GameResult?> bestScore(DrawMode mode) async {
    final list = await resultsFor(mode);
    if (list.isEmpty) return null;
    return list.reduce((a, b) => a.score >= b.score ? a : b);
  }

  Future<GameResult?> bestTime(DrawMode mode) async {
    final list = await resultsFor(mode);
    if (list.isEmpty) return null;
    return list.reduce((a, b) => a.elapsedSeconds <= b.elapsedSeconds ? a : b);
  }

  Future<double> winRate(DrawMode mode) async {
    final started = await gamesStarted(mode);
    if (started == 0) return 0;
    final won = (await resultsFor(mode)).length;
    return won / started;
  }
}

final statsRepositoryProvider = Provider<StatsRepository>(
  (ref) => StatsRepository(ref.watch(localStoreProvider)),
);
