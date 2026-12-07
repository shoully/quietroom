import 'package:shared_preferences/shared_preferences.dart';

class ScoreService {
  static const String _bestScoreKey = 'best_score';
  static const String _zenCoinsKey = 'zen_coins';
  static const String upgradeAbsorberHpKey = 'upgrade_absorber_hp';
  static const String upgradeSpawnRateKey = 'upgrade_spawn_rate';
  static const String upgradeFurnitureSizeKey = 'upgrade_furniture_size';
  static const String _furniturePositionsKey = 'furniture_positions';

  static Future<int> getBestScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_bestScoreKey) ?? 0;
  }

  static Future<void> saveBestScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_bestScoreKey) ?? 0;
    if (score > current) await prefs.setInt(_bestScoreKey, score);
  }

  static Future<int> getZenCoins() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_zenCoinsKey) ?? 0;
  }

  static Future<void> addZenCoins(int amount) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_zenCoinsKey) ?? 0;
    await prefs.setInt(_zenCoinsKey, current + amount);
  }

  static Future<void> spendZenCoins(int amount) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_zenCoinsKey) ?? 0;
    await prefs.setInt(_zenCoinsKey, (current - amount).clamp(0, 999999));
  }

  static Future<int> getUpgradeLevel(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(key) ?? 0;
  }

  static Future<void> setUpgradeLevel(String key, int level) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(key, level);
  }

  static Future<List<Map<String, double>>> getFurniturePositions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_furniturePositionsKey);
    if (raw == null) return [];
    return raw.map((s) {
      final parts = s.split(',');
      if (parts.length != 2) return <String, double>{};
      return {'x': double.tryParse(parts[0]) ?? 0, 'y': double.tryParse(parts[1]) ?? 0};
    }).where((m) => m.isNotEmpty).toList();
  }

  static Future<void> saveFurniturePositions(List<Map<String, double>> positions) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = positions.map((m) => '${m['x']},${m['y']}').toList();
    await prefs.setStringList(_furniturePositionsKey, raw);
  }
}
