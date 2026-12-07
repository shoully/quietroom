import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:quietroom/home/view/quiet_room_game.dart';
import 'package:quietroom/home/view/score_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.isDailyChallenge = false});
  final bool isDailyChallenge;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final QuietRoomGame _game;

  @override
  void initState() {
    super.initState();
    _game = QuietRoomGame(isDailyChallenge: widget.isDailyChallenge);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget(
        game: _game,
        overlayBuilderMap: {
          'UI': (context, QuietRoomGame game) => _GameHUD(game: game),
          'GameOver': (context, QuietRoomGame game) => _GameOverOverlay(game: game),
          'Victory': (context, QuietRoomGame game) => _VictoryOverlay(game: game),
          'Upgrades': (context, QuietRoomGame game) => _UpgradeOverlay(game: game),
        },
        initialActiveOverlays: const ['UI'],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// HUD
// ─────────────────────────────────────────────
class _GameHUD extends StatelessWidget {
  final QuietRoomGame game;
  const _GameHUD({required this.game});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return SizedBox.expand(child: Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: game.decibelNotifier,
            builder: (context, decibels, __) {
              final progress = (decibels / game.maxDecibels).clamp(0.0, 1.0);
              return Stack(
                children: [
                  Container(height: 10, color: Colors.black12),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 10,
                    width: MediaQuery.of(context).size.width * progress,
                    color: Color.lerp(Colors.cyanAccent, Colors.redAccent, progress),
                  ),
                  Positioned(
                    right: 6,
                    top: 0,
                    child: Text(
                      '${decibels.toInt()}dB',
                      style: const TextStyle(fontSize: 8, color: Colors.black38, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        Positioned(
          top: top + 14,
          left: 20,
          right: 20,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: game.decibelNotifier,
                builder: (context, decibels, __) {
                  final String label;
                  final Color color;
                  if (decibels < 30) { label = 'ZEN STABLE'; color = Colors.teal; }
                  else if (decibels < 70) { label = 'TENSION RISING'; color = Colors.orange; }
                  else { label = 'BREACH WARNING'; color = Colors.redAccent; }
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: color, width: 1.5),
                    ),
                    child: Text(label,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1, color: Colors.white,
                        shadows: [Shadow(color: color, blurRadius: 6)])),
                  );
                },
              ),

              ValueListenableBuilder<double>(
                valueListenable: game.timeNotifier,
                builder: (context, timeRemaining, __) {
                  final minutes = (timeRemaining / 60).floor();
                  final seconds = (timeRemaining % 60).floor();
                  final isUrgent = timeRemaining < 30;
                  return ValueListenableBuilder<int>(
                    valueListenable: game.scoreNotifier,
                    builder: (context, currentScore, __) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 300),
                            style: TextStyle(
                              color: isUrgent ? Colors.redAccent : Colors.black87,
                              fontWeight: FontWeight.w900,
                              fontSize: isUrgent ? 24 : 22,
                              letterSpacing: -1,
                            ),
                            child: Text('${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}'),
                          ),
                          Text('SCORE: $currentScore',
                            style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),

        // Zen coins display
        Positioned(
          top: top + 14,
          left: 20,
          child: ValueListenableBuilder<int>(
            valueListenable: game.zenCoinsNotifier,
            builder: (context, coins, __) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('🪙 $coins',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
              );
            },
          ),
        ),

        // 3-2-1 Countdown
        ValueListenableBuilder<int>(
          valueListenable: game.countdownNotifier,
          builder: (context, count, __) {
            if (!game.isCountingDown) return const SizedBox.shrink();
            final label = count > 0 ? '$count' : 'GO!';
            final color = count > 0 ? Colors.white : Colors.cyanAccent;
            return Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: Text(
                  label,
                  key: ValueKey(count),
                  style: TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.w900,
                    color: color,
                    shadows: const [Shadow(blurRadius: 20, color: Colors.black38)],
                  ),
                ),
              ),
            );
          },
        ),

        // Difficulty wave banner
        ValueListenableBuilder<String>(
          valueListenable: game.difficultyNotifier,
          builder: (context, banner, __) {
            if (banner.isEmpty) return const SizedBox.shrink();
            return _DifficultyBanner(label: banner);
          },
        ),

        // Wave notification
        ValueListenableBuilder<String>(
          valueListenable: game.waveNotifier,
          builder: (context, banner, __) {
            if (banner.isEmpty) return const SizedBox.shrink();
            return Positioned(
              bottom: 80,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(banner,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
                ),
              ),
            );
          },
        ),

        // Combo notifier
        ValueListenableBuilder<String>(
          valueListenable: game.comboNotifier,
          builder: (context, combo, __) {
            if (combo.isEmpty) return const SizedBox.shrink();
            return Positioned(
              bottom: 120,
              left: 0,
              right: 0,
              child: Center(
                child: Text(combo,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.cyanAccent,
                    shadows: [Shadow(blurRadius: 12, color: Colors.cyan)],
                  )),
              ),
            );
          },
        ),
      ],
    ));
  }
}

class _DifficultyBanner extends StatefulWidget {
  final String label;
  const _DifficultyBanner({required this.label});
  @override
  State<_DifficultyBanner> createState() => _DifficultyBannerState();
}

class _DifficultyBannerState extends State<_DifficultyBanner> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _ctrl.reverse();
    });
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FadeTransition(
        opacity: _opacity,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(widget.label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// GAME OVER
// ─────────────────────────────────────────────
class _GameOverOverlay extends StatefulWidget {
  final QuietRoomGame game;
  const _GameOverOverlay({required this.game});
  @override
  State<_GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<_GameOverOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(32),
            margin: const EdgeInsets.symmetric(horizontal: 40),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.92),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.redAccent, width: 2),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.crisis_alert, color: Colors.redAccent, size: 48),
                  const SizedBox(height: 8),
                  const Text('STORM BREACHED',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.redAccent, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  const SizedBox(height: 8),
                  Text('Sanctuary overwhelmed at ${widget.game.decibels.toInt()}dB',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white54, fontSize: 13)),
                  const SizedBox(height: 16),
                  _StatRow(label: 'FINAL SCORE', value: '${widget.game.score}', color: Colors.white),
                  _StatRow(label: 'BEST SCORE', value: '${widget.game.bestScore}', color: Colors.amber),
                  _StatRow(label: 'TIME SURVIVED', value: '${widget.game.timeSurvived.toInt()}s', color: Colors.white60),
                  _StatRow(label: 'PEAK NOISE', value: '${widget.game.peakDecibels.toInt()}dB', color: Colors.redAccent.withOpacity(0.8)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey[800],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            widget.game.overlays.add('Upgrades');
                          },
                          child: const Text('UPGRADES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => widget.game.reset(),
                          child: const Text('RESTORE SILENCE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// VICTORY
// ─────────────────────────────────────────────
class _VictoryOverlay extends StatefulWidget {
  final QuietRoomGame game;
  const _VictoryOverlay({required this.game});
  @override
  State<_VictoryOverlay> createState() => _VictoryOverlayState();
}

class _VictoryOverlayState extends State<_VictoryOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final bonus = ((widget.game.maxDecibels - widget.game.peakDecibels) * 20).toInt();
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(32),
            margin: const EdgeInsets.symmetric(horizontal: 40),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.cyanAccent.withOpacity(0.4), blurRadius: 40)],
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.cyanAccent, size: 48),
                  const Text('ZEN ASCENDED',
                    style: TextStyle(color: Colors.blueGrey, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  const SizedBox(height: 4),
                  const Text('The storm has subsided.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                  const Divider(height: 28),
                  _StatRow(label: 'BASE SCORE',   value: '${widget.game.score - bonus}', color: Colors.blueGrey),
                  _StatRow(label: 'ZEN BONUS',    value: '+$bonus', color: Colors.teal),
                  _StatRow(label: 'PEAK NOISE',   value: '${widget.game.peakDecibels.toInt()}dB', color: Colors.orange),
                  _StatRow(label: 'BEST SCORE',   value: '${widget.game.bestScore}', color: Colors.amber),
                  const Divider(height: 16),
                  _StatRow(label: 'TOTAL ZEN',    value: '${widget.game.score}', color: Colors.blueGrey[900]!),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey[800],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            widget.game.overlays.add('Upgrades');
                          },
                          child: const Text('UPGRADES', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            widget.game.isEndlessMode = true;
                            widget.game.isVictory = false;
                            widget.game.overlays.remove('Victory');
                          },
                          child: const Text('ENDLESS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueGrey[900],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => widget.game.reset(),
                          child: const Text('BEGIN ANEW', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// UPGRADES OVERLAY
// ─────────────────────────────────────────────
class _UpgradeOverlay extends StatefulWidget {
  final QuietRoomGame game;
  const _UpgradeOverlay({required this.game});
  @override
  State<_UpgradeOverlay> createState() => _UpgradeOverlayState();
}

class _UpgradeOverlayState extends State<_UpgradeOverlay> {
  int _hpLevel = 0;
  int _spawnLevel = 0;
  int _sizeLevel = 0;
  int _coins = 0;

  @override
  void initState() {
    super.initState();
    _loadLevels();
  }

  Future<void> _loadLevels() async {
    final hp = await ScoreService.getUpgradeLevel(ScoreService.upgradeAbsorberHpKey);
    final sp = await ScoreService.getUpgradeLevel(ScoreService.upgradeSpawnRateKey);
    final sz = await ScoreService.getUpgradeLevel(ScoreService.upgradeFurnitureSizeKey);
    final co = await ScoreService.getZenCoins();
    if (mounted) setState(() { _hpLevel = hp; _spawnLevel = sp; _sizeLevel = sz; _coins = co; });
  }

  Future<void> _purchase(String key, int cost, int maxLevel) async {
    await widget.game.purchaseUpgrade(key, cost, maxLevel);
    _loadLevels();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 32),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.blueGrey[900],
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.cyanAccent, width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('UPGRADES', style: TextStyle(color: Colors.cyanAccent, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 2)),
            const SizedBox(height: 4),
            Text('🪙 $_coins ZEN COINS', style: const TextStyle(color: Colors.amber, fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _UpgradeRow(
              label: 'Absorber HP',
              description: '+5 HP per level',
              level: _hpLevel,
              maxLevel: 5,
              cost: 50,
              coins: _coins,
              onBuy: () => _purchase(ScoreService.upgradeAbsorberHpKey, 50, 5),
            ),
            const SizedBox(height: 8),
            _UpgradeRow(
              label: 'Spawn Delay',
              description: '-0.2s per level',
              level: _spawnLevel,
              maxLevel: 5,
              cost: 75,
              coins: _coins,
              onBuy: () => _purchase(ScoreService.upgradeSpawnRateKey, 75, 5),
            ),
            const SizedBox(height: 8),
            _UpgradeRow(
              label: 'Furniture Size',
              description: '+5px per level',
              level: _sizeLevel,
              maxLevel: 5,
              cost: 60,
              coins: _coins,
              onBuy: () => _purchase(ScoreService.upgradeFurnitureSizeKey, 60, 5),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
                foregroundColor: Colors.blueGrey[900],
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => widget.game.overlays.remove('Upgrades'),
              child: const Text('CLOSE', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpgradeRow extends StatelessWidget {
  final String label;
  final String description;
  final int level;
  final int maxLevel;
  final int cost;
  final int coins;
  final VoidCallback onBuy;

  const _UpgradeRow({
    required this.label,
    required this.description,
    required this.level,
    required this.maxLevel,
    required this.cost,
    required this.coins,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    final maxed = level >= maxLevel;
    final canAfford = coins >= cost;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              Text(description, style: TextStyle(color: Colors.white54, fontSize: 11)),
              Text('Level $level/$maxLevel', style: TextStyle(color: Colors.cyanAccent.withOpacity(0.8), fontSize: 11)),
            ],
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: maxed ? Colors.grey : (canAfford ? Colors.amber : Colors.grey[700]),
            foregroundColor: Colors.black87,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: (maxed || !canAfford) ? null : onBuy,
          child: Text(maxed ? 'MAX' : '🪙 $cost', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// Shared stat row widget
// ─────────────────────────────────────────────
class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatRow({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color.withOpacity(0.7), letterSpacing: 1)),
          Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
