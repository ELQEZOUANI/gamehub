import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../core/pause.dart';
import '../../core/speak.dart';
import '../../services/stats_service.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen>
    with RunRecorder, PausesWhenInactive {
  static final _images = [
    for (var i = 1; i <= 29; i++) 'assets/memory/m$i.png',
  ];

  /// What VoiceOver says for m1 to m29, all different.
  static const _names = [
    'dog', 'gift', 'brain', 'Christmas stocking', 'flower with a dog face', //
    'delivery van', 'crocodile', 'cupcake', 'koala', 'giraffe with a hat',
    'paint palette', 'donuts', 'smiley', 'paw', 'pink flower',
    'tall cake', 'birthday cake', 'giraffe', 'dog food', 'books',
    'music notes', 'pizza', 'fish bowl', 'pig', 'money bag',
    'sandwich', 'yellow flower', 'dog in a bath', 'cow',
  ];

  int _level = 1;
  int _score = 0;
  int _timeLeft = 0;
  List<String> _cards = [];
  final Set<int> _matched = {};
  final List<int> _open = [];
  bool _paused = false;
  late final _clock = GameClock(() {
    setState(() => _timeLeft--);
    if (_timeLeft <= 0) unawaited(_timeUp());
  });
  Timer? _flipBack;

  @override
  String get gameTitle => 'Memory Match';
  @override
  String get statId => StatsService.gameMemoryMatch;
  @override
  int get runScore => _score;

  /// Columns and rows of a level. Never more than 5 columns, so that cards
  /// stay easy to tap on small phones.
  static (int, int) _grid(int level) => switch (level) {
        1 => (2, 2),
        2 => (2, 3),
        3 => (3, 4),
        4 => (4, 4),
        5 => (4, 5),
        _ => (5, 6),
      };

  static int _timeFor(int level) =>
      level <= 6 ? 30 + level * 15 : math.max(70, 120 - (level - 6) * 8);

  @override
  void initState() {
    super.initState();
    beginRun();
    _startLevel();
  }

  @override
  void dispose() {
    _clock.stop();
    _flipBack?.cancel();
    super.dispose();
  }

  @override
  void onAppInactive() {
    if (!_clock.isRunning) return;
    _clock.stop();
    if (_open.length == 2) _flipBack?.cancel();
    setState(() {
      _paused = true;
      // Two different cards must not stay open to be learned meanwhile.
      if (_open.length == 2) _open.clear();
    });
  }

  void _resume() {
    setState(() => _paused = false);
    _clock.resume();
  }

  void _startLevel() {
    _flipBack?.cancel();
    final (cols, rows) = _grid(_level);
    final picks = ([..._images]..shuffle()).take(cols * rows ~/ 2);
    setState(() {
      _cards = [...picks, ...picks]..shuffle();
      _matched.clear();
      _open.clear();
      _timeLeft = _timeFor(_level);
    });
    _clock.restart();
  }

  void _restart() {
    unawaited(finishRun());
    beginRun();
    _level = 1;
    _score = 0;
    _startLevel();
  }

  void _flip(int index) {
    if (_timeLeft <= 0 ||
        _open.length == 2 ||
        _open.contains(index) ||
        _matched.contains(index)) {
      return;
    }
    Fx.click();
    setState(() => _open.add(index));
    final pair = _open.length == 2 && _cards[_open[0]] == _cards[_open[1]];
    speak(context, '${_name(index)}${pair ? ', a pair' : ''}');
    if (_open.length < 2) return;

    if (_cards[_open[0]] == _cards[_open[1]]) {
      Fx.good();
      setState(() {
        _matched.addAll(_open);
        _open.clear();
        _score += 10;
      });
      if (_matched.length == _cards.length) _levelDone();
    } else {
      setState(() => _score = math.max(0, _score - 2));
      // With VoiceOver the second card is heard, which takes longer than a look.
      _flipBack = Timer(
          Duration(milliseconds: usesScreenReader(context) ? 1800 : 850),
          () => setState(_open.clear));
    }
  }

  void _levelDone() {
    _clock.stop();
    final bonus = _timeLeft * 2;
    setState(() => _score += bonus);
    _flipBack = Timer(const Duration(milliseconds: 600), () {
      showResultDialog(
        context,
        title: 'Level $_level complete!',
        message: 'Score $_score  •  Time bonus +$bonus',
        celebrate: true,
        color: AppColors.gold,
        actions: [
          ResultAction('Next level', () {
            _level++;
            _startLevel();
          }, icon: Icons.arrow_forward_rounded),
          ResultAction('Finish', () => Navigator.of(context).pop()),
        ],
      );
    });
  }

  Future<void> _timeUp() async {
    _clock.stop();
    _flipBack?.cancel();
    Fx.bad();
    final newBest = await finishRun();
    if (!mounted) return;
    await showResultDialog(
      context,
      title: 'Time\'s up!',
      message: 'You reached level $_level',
      score: _score,
      best: math.max(best, _score),
      newBest: newBest,
      color: AppColors.gold,
      actions: [
        ResultAction('Play again', _restart, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final (cols, rows) = _grid(_level);
    return GameScaffold(
      title: 'Memory Match',
      accent: AppColors.gold,
      child: Column(
        children: [
          StatRow([
            StatPill(label: 'LEVEL', value: '$_level', color: AppColors.teal),
            StatPill(label: 'SCORE', value: '$_score'),
            StatPill(
                label: 'TIME',
                value: '${math.max(0, _timeLeft)}s',
                color: _timeLeft <= 10 ? AppColors.coral : Colors.white),
            StatPill(
                label: 'BEST',
                value: '${math.max(best, _score)}',
                color: AppColors.gold),
          ]),
          const SizedBox(height: 12),
          if (_paused)
            Expanded(
                child: PausedPanel(color: AppColors.gold, onResume: _resume))
          else
            Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              final cell = math.min(
                  130.0,
                  math.min(constraints.maxWidth / cols,
                      constraints.maxHeight / rows));
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var r = 0; r < rows; r++)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var c = 0; c < cols; c++)
                            SizedBox.square(
                              dimension: cell,
                              child: Padding(
                                padding: EdgeInsets.all(cell * .05),
                                child: _card(r * cols + c, cell),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  String _name(int index) => _names[_images.indexOf(_cards[index])];

  Widget _card(int index, double cell) {
    final matched = _matched.contains(index);
    final up = matched || _open.contains(index);
    return Semantics(
      button: true,
      label: 'Card ${index + 1}',
      // The picture is only told while everyone can see it.
      value: up
          ? '${_name(index)}${matched ? ', matched' : ', face up'}'
          : 'face down',
      enabled: !up,
      excludeSemantics: true,
      onTap: up ? null : () => _flip(index),
      child: GestureDetector(
        key: ValueKey('card$index'),
        onTap: () => _flip(index),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: up ? 1 : 0),
          duration: context.motion(260),
          curve: Curves.easeInOut,
          builder: (_, t, __) {
            // The card turns around its vertical axis, changing face halfway.
            final front = t > .5;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0015)
                ..rotateY((front ? t - 1 : t) * math.pi),
              child: front
                  ? _face(index, matched, cell)
                  : _back(cell),
            );
          },
        ),
      ),
    );
  }

  Widget _face(int index, bool matched, double cell) {
    return AnimatedContainer(
      duration: context.motion(250),
      decoration: BoxDecoration(
        color: matched ? const Color(0xFFD9FFF3) : Colors.white,
        borderRadius: BorderRadius.circular(cell * .16),
        border: Border.all(
            color: matched ? AppColors.teal : Colors.white, width: 3),
      ),
      padding: EdgeInsets.all(cell * .08),
      child: Image.asset(_cards[index], cacheWidth: 300),
    );
  }

  Widget _back(double cell) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7C6CFF), Color(0xFF4B3FC9)],
        ),
        borderRadius: BorderRadius.circular(cell * .16),
        border: Border.all(color: Colors.white.withValues(alpha: .25), width: 2),
      ),
      child: Icon(Icons.auto_awesome_rounded,
          color: Colors.white.withValues(alpha: .75), size: cell * .38),
    );
  }
}
