import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight persistent store for player progress and records.
class GameStorage {
  GameStorage._();
  static final GameStorage instance = GameStorage._();

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  int get bestScore => _prefs.getInt('bestScore') ?? 0;
  int get bestStreak => _prefs.getInt('bestStreak') ?? 0;
  int get totalCorrect => _prefs.getInt('totalCorrect') ?? 0;
  int get levelsCompleted => _prefs.getInt('levelsCompleted') ?? 0;
  Set<String> get unlocked => (_prefs.getStringList('unlocked') ?? const []).toSet();

  Future<void> submitGame({
    required int score,
    required int streak,
    required int correct,
    required int levels,
    required Set<String> discovered,
  }) async {
    if (score > bestScore) await _prefs.setInt('bestScore', score);
    if (streak > bestStreak) await _prefs.setInt('bestStreak', streak);
    await _prefs.setInt('totalCorrect', totalCorrect + correct);
    await _prefs.setInt('levelsCompleted', levelsCompleted + levels);
    final merged = {...unlocked, ...discovered};
    await _prefs.setStringList('unlocked', merged.toList());
  }
}
