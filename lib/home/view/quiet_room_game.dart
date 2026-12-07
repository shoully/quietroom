import 'dart:async';
import 'dart:math';
import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quietroom/home/view/score_service.dart';

final _rng = Random();

enum ShardType { normal, heavy, splitter }

enum FurnitureType { absorber, reflector, slower }

class QuietRoomGame extends FlameGame with DragCallbacks, HasCollisionDetection {
  QuietRoomGame({this.isDailyChallenge = false});

  late PositionComponent focusGoal;
  late RectangleComponent background;
  late RectangleComponent vignette;

  final List<String> furnitureAssets = [
    'couch.png', 'table.png', 'chair-red.png', 'chair-blue.png', 'round-table.png'
  ];

  // Per-game RNG: daily challenge uses a date seed so all players face identical patterns
  late Random _gr;

  double decibels = 0.0;
  final double maxDecibels = 100.0;
  int score = 0;
  bool isGameOver = false;
  bool isVictory = false;
  bool isCountingDown = true;
  bool isEndlessMode = false;
  bool isDailyChallenge;

  double peakDecibels = 0.0;
  double timeSurvived = 0.0;

  int bestScore = 0;
  int zenCoins = 0;
  int _upgradeAbsorberHp = 0;
  int _upgradeSpawnRate = 0;
  int _upgradeFurnitureSize = 0;

  final ValueNotifier<double> decibelNotifier = ValueNotifier(0.0);
  final ValueNotifier<double> timeNotifier = ValueNotifier(300.0);
  final ValueNotifier<int> scoreNotifier = ValueNotifier(0);
  final ValueNotifier<int> countdownNotifier = ValueNotifier(3);
  final ValueNotifier<String> difficultyNotifier = ValueNotifier('');
  final ValueNotifier<String> comboNotifier = ValueNotifier('');
  final ValueNotifier<String> waveNotifier = ValueNotifier('');
  final ValueNotifier<int> zenCoinsNotifier = ValueNotifier(0);

  double gameTimeRemaining = 300.0;
  late Timer spawnTimer;
  late Timer scoreTimer;
  double spawnInterval = 3.0;
  double noiseSpeed = 120.0;
  double noiseSize = 25.0;
  double _lastProgress = -1.0;
  int _lastDisplayedSecond = -1;
  double _countdownElapsed = 0.0;
  bool _difficultyPhase1 = false;
  bool _difficultyPhase2 = false;
  final List<SonicShard> _activeShards = [];

  int _comboCount = 0;
  double _lastDeflectTime = 0.0;
  double _totalElapsed = 0.0;
  double _currentMultiplier = 1.0;

  double _regenTimer = 0.0;

  int _waveNumber = 1;
  bool _isWavePause = false;
  double _wavePauseElapsed = 0.0;
  double _waveTimer = 0.0;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // Seed: daily challenge uses today's date so every player gets identical patterns
    _gr = isDailyChallenge ? DailyChallengeService.getDailyRandom() : _rng;

    bestScore = await ScoreService.getBestScore();
    zenCoins = await ScoreService.getZenCoins();
    zenCoinsNotifier.value = zenCoins;
    final hpUpgrade = await ScoreService.getUpgradeLevel(ScoreService.upgradeAbsorberHpKey);
    final spawnUpgrade = await ScoreService.getUpgradeLevel(ScoreService.upgradeSpawnRateKey);
    final sizeUpgrade = await ScoreService.getUpgradeLevel(ScoreService.upgradeFurnitureSizeKey);
    _upgradeAbsorberHp = hpUpgrade;
    _upgradeSpawnRate = spawnUpgrade;
    _upgradeFurnitureSize = sizeUpgrade;
    spawnInterval = 3.0 - (spawnUpgrade * 0.2);

    background = RectangleComponent(
      size: size,
      paint: Paint()..color = const Color(0xFFE0EAFC),
      priority: 0,
    );
    add(background);

    add(RectangleComponent(
      position: Vector2(0, size.y * 0.45),
      size: Vector2(size.x, size.y * 0.55),
      paint: Paint()..color = const Color(0xFFF5F5DC),
      priority: 1,
    ));

    for (int i = 0; i < 15; i++) {
      add(AmbientMote(roomSize: size)..priority = 2);
    }

    try {
      final wallPic = await loadSprite('wall-picture.png');
      focusGoal = SpriteComponent(
        sprite: wallPic,
        size: Vector2(180, 100),
        position: Vector2(size.x / 2, size.y * 0.25),
        anchor: Anchor.center,
        priority: 3,
      )..add(RectangleHitbox());
    } catch (e) {
      focusGoal = RectangleComponent(
        size: Vector2(180, 100),
        position: Vector2(size.x / 2, size.y * 0.25),
        anchor: Anchor.center,
        paint: Paint()..color = Colors.purpleAccent,
        priority: 3,
      )..add(RectangleHitbox());
    }
    add(focusGoal);

    await _addInitialFurniture();

    vignette = RectangleComponent(
      size: size,
      paint: Paint()..color = Colors.red.withOpacity(0.0),
      priority: 10,
    );
    add(vignette);

    spawnTimer = Timer(spawnInterval, onTick: _spawnNoise, repeat: true);
    scoreTimer = Timer(1.0, onTick: _updateScore, repeat: true);
  }

  void registerDeflect() {
    final now = _totalElapsed;
    if (now - _lastDeflectTime < 2.0) {
      _comboCount++;
      _currentMultiplier = (1.0 + _comboCount * 0.5).clamp(1.0, 5.0);
      comboNotifier.value = 'x${_currentMultiplier.toStringAsFixed(1)} COMBO!';
    } else {
      _comboCount = 1;
      _currentMultiplier = 1.0;
      comboNotifier.value = '';
    }
    _lastDeflectTime = now;
  }

  void _updateScore() {
    if (decibels < 30) score += (15 * _currentMultiplier).round();
    else if (decibels < 70) score += (5 * _currentMultiplier).round();
    else score += (1 * _currentMultiplier).round();
    scoreNotifier.value = score;
  }

  Future<void> _addInitialFurniture() async {
    final savedPositions = await ScoreService.getFurniturePositions();
    double spacing = size.x / (furnitureAssets.length + 1);
    final baseSize = 90.0 + (_upgradeFurnitureSize * 5.0);

    for (int i = 0; i < furnitureAssets.length; i++) {
      final asset = furnitureAssets[i];
      FurnitureType type = asset.contains('couch') ? FurnitureType.absorber :
                          asset.contains('table') ? FurnitureType.reflector : FurnitureType.slower;

      Vector2 pos;
      if (i < savedPositions.length && savedPositions[i].isNotEmpty) {
        pos = Vector2(savedPositions[i]['x']!, savedPositions[i]['y']!);
      } else {
        pos = Vector2(spacing * (i + 1), size.y * 0.8);
      }

      final int maxHp = type == FurnitureType.absorber ? 20 + _upgradeAbsorberHp * 5 : 20;

      try {
        final sprite = await loadSprite(asset);
        add(FurnitureComponent(
          furnitureType: type,
          sprite: sprite,
          position: pos,
          size: Vector2(baseSize, baseSize),
          priority: 4,
          maxHealth: maxHp,
        )..anchor = Anchor.center);
      } catch (e) {
        Color fallbackColor = type == FurnitureType.absorber ? Colors.white :
                              type == FurnitureType.reflector ? Colors.blue : Colors.orange;
        add(FallbackFurniture(
          furnitureType: type,
          position: pos,
          size: Vector2(baseSize, baseSize),
          paint: Paint()..color = fallbackColor,
          priority: 4,
        )..anchor = Anchor.center);
      }
    }
  }

  void _saveFurniturePositions() {
    final positions = <Map<String, double>>[];
    for (final c in children.whereType<FurnitureComponent>()) {
      positions.add({'x': c.position.x, 'y': c.position.y});
    }
    for (final c in children.whereType<FallbackFurniture>()) {
      positions.add({'x': c.position.x, 'y': c.position.y});
    }
    unawaited(ScoreService.saveFurniturePositions(positions));
  }

  void _spawnNoise() {
    if (isGameOver || isVictory) return;
    final side = _gr.nextInt(4);
    Vector2 spawnPos;
    switch (side) {
      case 0: spawnPos = Vector2(_gr.nextDouble() * size.x, -20); break;
      case 1: spawnPos = Vector2(size.x + 20, _gr.nextDouble() * size.y); break;
      case 2: spawnPos = Vector2(_gr.nextDouble() * size.x, size.y + 20); break;
      default: spawnPos = Vector2(-20, _gr.nextDouble() * size.y); break;
    }

    final roll = _gr.nextDouble();
    ShardType type;
    double spd = noiseSpeed;
    double sz = noiseSize;
    if (roll < 0.1) {
      type = ShardType.splitter;
      sz *= 1.1;
    } else if (roll < 0.3) {
      type = ShardType.heavy;
      spd *= 0.6;
      sz *= 1.8;
    } else {
      type = ShardType.normal;
    }

    final shard = SonicShard(
      position: spawnPos,
      target: focusGoal.position,
      speed: spd,
      shardSize: sz,
      priority: 5,
      shardType: type,
    );
    _activeShards.add(shard);
    add(shard);
  }

  void _spawnNoiseAt(Vector2 pos) {
    if (isGameOver || isVictory) return;
    final shard = SonicShard(
      position: pos.clone(),
      target: focusGoal.position,
      speed: noiseSpeed,
      shardSize: noiseSize,
      priority: 5,
      shardType: ShardType.normal,
    );
    _activeShards.add(shard);
    add(shard);
  }

  void triggerBreachFeedback() {
    camera.viewfinder.add(
      MoveEffect.by(
        Vector2(10, 5),
        EffectController(duration: 0.05, reverseDuration: 0.05, repeatCount: 2),
      ),
    );
    vignette.add(OpacityEffect.to(
      0.3,
      EffectController(duration: 0.1, reverseDuration: 0.2),
    ));
  }

  void createZenBurst(Vector2 position, Color color) {
    for (int i = 0; i < 5; i++) {
      add(ZenParticle(position: position, color: color)..priority = 6);
    }
  }

  Future<void> purchaseUpgrade(String key, int cost, int maxLevel) async {
    final current = await ScoreService.getUpgradeLevel(key);
    if (current >= maxLevel) return;
    final coins = await ScoreService.getZenCoins();
    if (coins < cost) return;
    await ScoreService.spendZenCoins(cost);
    await ScoreService.setUpgradeLevel(key, current + 1);
    zenCoins -= cost;
    zenCoinsNotifier.value = zenCoins;
  }

  @override
  void update(double dt) {
    if (isGameOver || isVictory) return;
    super.update(dt);

    if (isCountingDown) {
      _countdownElapsed += dt;
      final val = (3 - _countdownElapsed.floor()).clamp(0, 3);
      if (val != countdownNotifier.value) countdownNotifier.value = val;
      if (_countdownElapsed >= 3.0) {
        isCountingDown = false;
        countdownNotifier.value = 0;
        _spawnNoise();
      }
      scoreTimer.update(dt);
      return;
    }

    _totalElapsed += dt;

    if (decibels < 30) {
      _regenTimer += dt;
      if (_regenTimer >= 10.0) {
        _regenTimer = 0;
        for (final c in children.whereType<FurnitureComponent>()) {
          if (c.furnitureType == FurnitureType.absorber && c.health < c.maxHealth) c.heal(1);
        }
        for (final c in children.whereType<FallbackFurniture>()) {
          if (c.furnitureType == FurnitureType.absorber && c.health < 20) {
            c.health = (c.health + 1).clamp(0, 20);
          }
        }
      }
    } else {
      _regenTimer = 0;
    }

    gameTimeRemaining -= dt;
    timeSurvived = 300.0 - gameTimeRemaining;

    _waveTimer += dt;
    if (_waveTimer >= 55.0 && !_isWavePause && !isCountingDown) {
      _waveTimer = 0;
      _waveNumber++;
      _isWavePause = true;
      _wavePauseElapsed = 0;
      waveNotifier.value = '⚡ WAVE $_waveNumber INCOMING';
    }
    if (_isWavePause) {
      _wavePauseElapsed += dt;
      if (_wavePauseElapsed >= 3.0) {
        _isWavePause = false;
        waveNotifier.value = '';
        for (int i = 0; i < (_waveNumber + 1).clamp(2, 8); i++) _spawnNoise();
      }
    }
    if (!_isWavePause) spawnTimer.update(dt);

    scoreTimer.update(dt);

    if (decibels > peakDecibels) peakDecibels = decibels;

    final progress = ((decibels / maxDecibels).clamp(0.0, 1.0) * 100).roundToDouble() / 100;
    if (progress != _lastProgress) {
      background.paint.color = Color.lerp(
        const Color(0xFFE0EAFC),
        const Color(0xFFFF5F6D),
        progress,
      )!;
      _lastProgress = progress;
    }

    if (decibelNotifier.value != decibels) decibelNotifier.value = decibels;
    final currentSecond = gameTimeRemaining.floor();
    if (currentSecond != _lastDisplayedSecond) {
      _lastDisplayedSecond = currentSecond;
      timeNotifier.value = gameTimeRemaining;
    }

    double elapsed = 300.0 - gameTimeRemaining;
    double newInterval = spawnInterval;
    if (elapsed > 240) {
      newInterval = 0.35; noiseSpeed = 240.0; noiseSize = 35.0;
      if (!_difficultyPhase2) {
        _difficultyPhase2 = true;
        difficultyNotifier.value = 'STORM UNLEASHED';
      }
    } else if (elapsed > 120) {
      newInterval = 0.8; noiseSpeed = 180.0; noiseSize = 30.0;
      if (!_difficultyPhase1) {
        _difficultyPhase1 = true;
        difficultyNotifier.value = 'NOISE INTENSIFIES';
      }
    }
    if (newInterval != spawnInterval) {
      spawnInterval = newInterval;
      spawnTimer.limit = spawnInterval;
    }

    if (decibels >= maxDecibels) {
      decibels = maxDecibels;
      isGameOver = true;
      unawaited(ScoreService.saveBestScore(score));
      final earned = score ~/ 100;
      zenCoins += earned;
      zenCoinsNotifier.value = zenCoins;
      unawaited(ScoreService.addZenCoins(earned));
      _saveFurniturePositions();
      if (isDailyChallenge) unawaited(DailyChallengeService.markAttempted());
      overlays.add('GameOver');
    }

    if (gameTimeRemaining <= 0) {
      gameTimeRemaining = 0;
      if (isEndlessMode) {
        // keep playing, difficulty keeps scaling
      } else {
        isVictory = true;
        score += ((maxDecibels - decibels) * 20).toInt();
        scoreNotifier.value = score;
        unawaited(ScoreService.saveBestScore(score));
        final earned = score ~/ 100;
        zenCoins += earned;
        zenCoinsNotifier.value = zenCoins;
        unawaited(ScoreService.addZenCoins(earned));
        _saveFurniturePositions();
        if (isDailyChallenge) unawaited(DailyChallengeService.markAttempted());
        overlays.add('Victory');
      }
    }
  }

  void reset() {
    // Re-seed: daily challenge resets to same seed so replay is identical
    _gr = isDailyChallenge ? DailyChallengeService.getDailyRandom() : _rng;
    decibels = 0;
    score = 0;
    peakDecibels = 0.0;
    timeSurvived = 0.0;
    gameTimeRemaining = 300.0;
    isGameOver = false;
    isVictory = false;
    isEndlessMode = false;
    isCountingDown = true;
    _countdownElapsed = 0.0;
    _difficultyPhase1 = false;
    _difficultyPhase2 = false;
    spawnInterval = 3.0 - (_upgradeSpawnRate * 0.2);
    noiseSpeed = 120.0;
    noiseSize = 25.0;
    _lastProgress = -1.0;
    _lastDisplayedSecond = -1;
    spawnTimer.limit = spawnInterval;
    decibelNotifier.value = 0.0;
    timeNotifier.value = 300.0;
    scoreNotifier.value = 0;
    countdownNotifier.value = 3;
    difficultyNotifier.value = '';
    comboNotifier.value = '';
    waveNotifier.value = '';
    _comboCount = 0;
    _currentMultiplier = 1.0;
    _regenTimer = 0;
    _waveNumber = 1;
    _isWavePause = false;
    _wavePauseElapsed = 0;
    _waveTimer = 0;
    overlays.remove('GameOver');
    overlays.remove('Victory');
    for (final s in _activeShards) s.removeFromParent();
    _activeShards.clear();
    background.paint.color = const Color(0xFFE0EAFC);
    removeWhere((c) => c is FurnitureComponent || c is FallbackFurniture);
    _addInitialFurniture();
  }
}

class AmbientMote extends CircleComponent {
  final Vector2 roomSize;
  AmbientMote({required this.roomSize}) : super(
    radius: 2.0,
    paint: Paint()..color = Colors.white.withOpacity(0.6),
  );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    position = Vector2(_rng.nextDouble() * roomSize.x, _rng.nextDouble() * roomSize.y);
    _move();
  }

  void _move() {
    add(MoveByEffect(
      Vector2(_rng.nextDouble() * 100 - 50, _rng.nextDouble() * 100 - 50),
      EffectController(duration: 3 + _rng.nextDouble() * 5),
      onComplete: _move,
    ));
  }
}

class ZenParticle extends CircleComponent {
  final Color color;
  ZenParticle({required super.position, this.color = Colors.white}) : super(radius: 3.0, paint: Paint()..color = color);
  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(MoveByEffect(Vector2(_rng.nextDouble() * 80 - 40, _rng.nextDouble() * 80 - 40), EffectController(duration: 0.6)));
    add(OpacityEffect.fadeOut(EffectController(duration: 0.6), onComplete: removeFromParent));
  }
}

// ----------------- FURNITURE COMPONENTS -----------------

class FurnitureComponent extends SpriteComponent with DragCallbacks, CollisionCallbacks, TapCallbacks {
  final FurnitureType furnitureType;
  int maxHealth;
  late int health;
  late CircleComponent aura;
  late Paint _auraOn;
  late Paint _auraOff;
  RectangleComponent? _healthBar;

  bool _abilityReady = true;
  double _abilityCooldown = 0.0;
  double _lastTapTime = 0.0;
  static const double _cooldownDuration = 12.0;

  FurnitureComponent({
    required this.furnitureType,
    this.maxHealth = 20,
    super.sprite,
    super.position,
    super.size,
    super.priority,
  }) {
    health = maxHealth;
    add(RectangleHitbox());
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    Color auraColor = furnitureType == FurnitureType.absorber ? Colors.white :
                    furnitureType == FurnitureType.reflector ? Colors.cyanAccent : Colors.amberAccent;

    _auraOff = Paint()..color = auraColor.withOpacity(0.0)..style = PaintingStyle.stroke..strokeWidth = 2;
    _auraOn  = Paint()..color = auraColor.withOpacity(0.4)..style = PaintingStyle.stroke..strokeWidth = 2;

    aura = CircleComponent(
      radius: size.x * 0.7,
      anchor: Anchor.center,
      position: size / 2,
      paint: _auraOff,
    );
    add(aura);

    if (furnitureType == FurnitureType.absorber) {
      add(RectangleComponent(
        position: Vector2(0, size.y + 4),
        size: Vector2(size.x, 5),
        paint: Paint()..color = Colors.black26,
      ));
      _healthBar = RectangleComponent(
        position: Vector2(0, size.y + 4),
        size: Vector2(size.x, 5),
        paint: Paint()..color = Colors.green,
      );
      add(_healthBar!);
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
    if (now - _lastTapTime < 0.4 && _abilityReady) {
      _activateAbility();
      _abilityReady = false;
      _abilityCooldown = _cooldownDuration;
      HapticFeedback.mediumImpact();
    }
    _lastTapTime = now;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!_abilityReady) {
      _abilityCooldown -= dt;
      if (_abilityCooldown <= 0) {
        _abilityReady = true;
        _abilityCooldown = 0;
      }
    }
  }

  void _activateAbility() {
    final game = findGame()! as QuietRoomGame;
    switch (furnitureType) {
      case FurnitureType.absorber:
        final shield = CircleComponent(
          radius: size.x * 1.2,
          position: size / 2,
          anchor: Anchor.center,
          paint: Paint()..color = Colors.white.withOpacity(0.3)..style = PaintingStyle.stroke..strokeWidth = 4,
          priority: 7,
        );
        add(shield);
        shield.add(OpacityEffect.fadeOut(EffectController(duration: 3.0), onComplete: shield.removeFromParent));
        break;
      case FurnitureType.reflector:
        for (final s in game._activeShards) {
          if ((s.position - absoluteCenter).length < 150) {
            s.direction = -s.direction;
            s.paint.color = Colors.purpleAccent;
          }
        }
        game.createZenBurst(absoluteCenter, Colors.purpleAccent);
        break;
      case FurnitureType.slower:
        for (final s in game._activeShards) {
          s.speed = 5.0;
          Future.delayed(const Duration(seconds: 2), () => s.speed = s.originalSpeed);
        }
        game.createZenBurst(absoluteCenter, Colors.amberAccent);
        break;
    }
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    HapticFeedback.selectionClick();
    aura.paint = _auraOn;
    scale = Vector2.all(1.05);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    aura.paint = _auraOff;
    scale = Vector2.all(1.0);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    position += event.localDelta;
    final gs = (findGame()! as QuietRoomGame).size;
    position.x = position.x.clamp(size.x / 2, gs.x - size.x / 2);
    position.y = position.y.clamp(size.y / 2, gs.y - size.y / 2);
  }

  void takeDamage() {
    if (furnitureType == FurnitureType.absorber) {
      health--;
      opacity = (health / maxHealth).clamp(0.3, 1.0);
      _healthBar?.size.x = (size.x * (health / maxHealth)).clamp(0, size.x);
      _healthBar?.paint.color = Color.lerp(Colors.red, Colors.green, health / maxHealth)!;
      if (health <= 0) removeFromParent();
    }
  }

  void heal(int amount) {
    health = (health + amount).clamp(0, maxHealth);
    opacity = (health / maxHealth).clamp(0.3, 1.0);
    _healthBar?.size.x = (size.x * (health / maxHealth)).clamp(0, size.x);
    _healthBar?.paint.color = Color.lerp(Colors.red, Colors.green, health / maxHealth)!;
  }
}

class FallbackFurniture extends RectangleComponent with DragCallbacks, CollisionCallbacks, TapCallbacks {
  final FurnitureType furnitureType;
  int health = 20;

  bool _abilityReady = true;
  double _abilityCooldown = 0.0;
  double _lastTapTime = 0.0;
  static const double _cooldownDuration = 12.0;

  FallbackFurniture({required this.furnitureType, super.position, super.size, super.paint, super.priority}) {
    add(RectangleHitbox());
  }

  @override
  void onTapDown(TapDownEvent event) {
    final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
    if (now - _lastTapTime < 0.4 && _abilityReady) {
      _activateAbility();
      _abilityReady = false;
      _abilityCooldown = _cooldownDuration;
      HapticFeedback.mediumImpact();
    }
    _lastTapTime = now;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!_abilityReady) {
      _abilityCooldown -= dt;
      if (_abilityCooldown <= 0) {
        _abilityReady = true;
        _abilityCooldown = 0;
      }
    }
  }

  void _activateAbility() {
    final game = findGame()! as QuietRoomGame;
    for (final s in game._activeShards) {
      s.speed = 5.0;
      Future.delayed(const Duration(seconds: 2), () => s.speed = s.originalSpeed);
    }
    game.createZenBurst(absoluteCenter, Colors.amberAccent);
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    HapticFeedback.selectionClick();
    scale = Vector2.all(1.05);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    scale = Vector2.all(1.0);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    position += event.localDelta;
    final gs = (findGame()! as QuietRoomGame).size;
    position.x = position.x.clamp(size.x / 2, gs.x - size.x / 2);
    position.y = position.y.clamp(size.y / 2, gs.y - size.y / 2);
  }

  void takeDamage() {
    if (furnitureType == FurnitureType.absorber) {
      health--;
      paint.color = paint.color.withOpacity((health / 20).clamp(0.3, 1.0));
      if (health <= 0) removeFromParent();
    }
  }
}

// ----------------- ENEMIES -----------------

class SonicShard extends PolygonComponent with CollisionCallbacks, HasGameReference<QuietRoomGame> {
  late Vector2 direction;
  double speed;
  final double shardSize;
  late double originalSpeed;
  final ShardType shardType;
  int _heavyHits = 0;

  static List<Vector2> _verts(double s) => [
    Vector2(0, -s),
    Vector2(s * 0.6, s * 0.4),
    Vector2(0, s * 0.2),
    Vector2(-s * 0.6, s * 0.4),
  ];

  static Paint _paintForType(ShardType t) => Paint()
    ..color = (t == ShardType.heavy
        ? Colors.deepOrange
        : t == ShardType.splitter
            ? Colors.cyanAccent
            : Colors.redAccent).withOpacity(0.9);

  SonicShard({
    required super.position,
    required Vector2 target,
    this.speed = 120.0,
    this.shardSize = 25.0,
    super.priority,
    this.shardType = ShardType.normal,
  }) : super(
    _verts(shardSize),
    paint: _paintForType(shardType),
    anchor: Anchor.center,
  ) {
    originalSpeed = speed;
    direction = (target - position).normalized();
    add(PolygonHitbox(_verts(shardSize)));
  }

  @override
  void update(double dt) {
    super.update(dt);
    position += direction * speed * dt;
    angle += 5 * dt;

    if (position.x < -200 || position.x > game.size.x + 200 || position.y < -200 || position.y > game.size.y + 200) {
      game._activeShards.remove(this);
      removeFromParent();
    }
  }

  @override
  void onCollisionStart(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollisionStart(intersectionPoints, other);

    // Chain reaction: shard-shard collision
    if (other is SonicShard && other != this) {
      game.score += 500;
      game.scoreNotifier.value = game.score;
      game.comboNotifier.value = '⚡ ZEN CHAIN! +500';
      Future.delayed(const Duration(seconds: 2), () {
        if (game.comboNotifier.value == '⚡ ZEN CHAIN! +500') game.comboNotifier.value = '';
      });
      game.createZenBurst(position, Colors.cyanAccent);
      game._activeShards.remove(other);
      other.removeFromParent();
      game._activeShards.remove(this);
      removeFromParent();
      return;
    }

    FurnitureType? hitType;
    if (other is FurnitureComponent) hitType = other.furnitureType;
    if (other is FallbackFurniture) hitType = other.furnitureType;

    if (hitType != null) {
      // Splitter: spawn 2 normal shards, no absorber damage
      if (shardType == ShardType.splitter) {
        game.createZenBurst(position, paint.color);
        game._spawnNoiseAt(position);
        game._spawnNoiseAt(position);
        game._activeShards.remove(this);
        removeFromParent();
        return;
      }

      game.createZenBurst(position, paint.color);
      switch (hitType) {
        case FurnitureType.absorber:
          if (shardType == ShardType.heavy) {
            if (other is FurnitureComponent) other.takeDamage();
            if (other is FallbackFurniture) other.takeDamage();
            _heavyHits++;
            if (_heavyHits < 2) break; // survive first hit
            game._activeShards.remove(this);
            removeFromParent();
          } else {
            if (other is FurnitureComponent) other.takeDamage();
            if (other is FallbackFurniture) other.takeDamage();
            game._activeShards.remove(this);
            removeFromParent();
          }
          break;
        case FurnitureType.reflector:
          direction = -direction;
          paint.color = Colors.cyanAccent;
          speed *= 1.8;
          game.registerDeflect();
          break;
        case FurnitureType.slower:
          speed *= 0.25;
          paint.color = Colors.amberAccent;
          game.registerDeflect();
          break;
      }
    } else if (other == game.focusGoal) {
      final damage = shardType == ShardType.heavy ? 12.0 : 6.0;
      game.decibels += damage;
      HapticFeedback.heavyImpact();
      game.createZenBurst(position, Colors.red);
      game.triggerBreachFeedback();
      game._activeShards.remove(this);
      removeFromParent();
    }
  }

  @override
  void onCollisionEnd(PositionComponent other) {
    super.onCollisionEnd(other);
    FurnitureType? hitType;
    if (other is FurnitureComponent) hitType = other.furnitureType;
    if (other is FallbackFurniture) hitType = other.furnitureType;

    if (hitType == FurnitureType.slower) {
      speed = originalSpeed;
      paint.color = Colors.redAccent;
    }
  }
}

// ----------------- DAILY CHALLENGE SERVICE -----------------

class DailyChallengeService {
  static String get _todayKey => 'daily_${DateTime.now().year}_${DateTime.now().month}_${DateTime.now().day}';

  static Future<bool> hasAttemptedToday() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_todayKey) ?? false;
  }

  static Future<void> markAttempted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_todayKey, true);
  }

  static Random getDailyRandom() {
    final now = DateTime.now();
    return Random(now.year * 10000 + now.month * 100 + now.day);
  }
}
