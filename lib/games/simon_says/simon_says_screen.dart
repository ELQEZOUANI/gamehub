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

enum _Phase { ready, watching, playing, over }

class SimonSaysScreen extends StatefulWidget {
  /// Fixes the sequence in tests.
  final math.Random? random;

  const SimonSaysScreen({super.key, this.random});

  @override
  State<SimonSaysScreen> createState() => _SimonSaysScreenState();
}

class _SimonSaysScreenState extends State<SimonSaysScreen>
    with RunRecorder, PausesWhenInactive {
  static const _colors = [
    Color(0xFFFF4D6A),
    Color(0xFF3D9BFF),
    Color(0xFFFFC531),
    Color(0xFF2FCB8A),
  ];
  static const _names = ['Red', 'Blue', 'Yellow', 'Green'];

  late final _random = widget.random ?? math.Random();
  final List<int> _sequence = [];
  _Phase _phase = _Phase.ready;
  int _position = 0;
  int _score = 0;
  int _lit = -1;

  /// Position in the pattern being shown.
  int _shown = 0;

  // One pending step at a time, cancelled when the player leaves.
  Timer? _step;
  Timer? _flash;

  @override
  String get gameTitle => 'Simon Says';
  @override
  String get statId => StatsService.gameSimonSays;
  @override
  int get runScore => _score;

  @override
  void dispose() {
    _step?.cancel();
    _flash?.cancel();
    super.dispose();
  }

  @override
  void onAppInactive() {
    if (_phase != _Phase.watching) return;
    _step?.cancel();
    setState(() => _lit = -1);
  }

  /// The pattern goes on with the color that was interrupted.
  @override
  void onAppResumed() {
    if (_phase != _Phase.watching) return;
    _step?.cancel();
    _step = Timer(const Duration(milliseconds: 750), () => _show(_shown));
  }

  void _start() {
    beginRun();
    setState(() {
      _sequence.clear();
      _score = 0;
    });
    _nextRound();
  }

  void _nextRound() {
    _sequence.add(_random.nextInt(4));
    _shown = 0;
    setState(() => _phase = _Phase.watching);
    _step = Timer(const Duration(milliseconds: 750), () => _show(0));
  }

  void _show(int index) {
    _shown = index;
    if (index == _sequence.length) {
      setState(() {
        _phase = _Phase.playing;
        _position = 0;
      });
      return;
    }
    // Longer sequences play a little faster.
    final on = math.max(220, 430 - _sequence.length * 14);
    setState(() => _lit = _sequence[index]);
    Fx.tone(_sequence[index]);
    speak(context, _names[_sequence[index]]);
    _step = Timer(Duration(milliseconds: on), () {
      setState(() => _lit = -1);
      _step = Timer(const Duration(milliseconds: 160), () => _show(index + 1));
    });
  }

  void _tap(int index) {
    if (_phase != _Phase.playing) return;
    if (_sequence[_position] != index) {
      unawaited(_gameOver());
      return;
    }
    Fx.tone(index);
    setState(() => _lit = index);
    _flash?.cancel();
    _flash = Timer(const Duration(milliseconds: 180),
        () => setState(() => _lit = -1));
    if (++_position == _sequence.length) {
      setState(() => _score++);
      _nextRound();
    }
  }

  Future<void> _gameOver() async {
    setState(() => _phase = _Phase.over);
    Fx.bad();
    final newBest = await finishRun();
    if (!mounted) return;
    await showResultDialog(
      context,
      title: 'Wrong color',
      message: 'It was ${_names[_sequence[_position]].toLowerCase()}',
      score: _score,
      best: math.max(best, _score),
      newBest: newBest,
      color: AppColors.violet,
      actions: [
        ResultAction('Play again', _start, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Simon Says',
      child: Column(
        children: [
          StatRow([
            StatPill(label: 'ROUNDS', value: '$_score', color: AppColors.teal),
            StatPill(
                label: 'BEST',
                value: '${math.max(best, _score)}',
                color: AppColors.gold),
          ]),
          const SizedBox(height: 20),
          Text(
            switch (_phase) {
              _Phase.ready => 'Repeat the pattern',
              _Phase.watching => 'Watch…',
              _Phase.playing => 'Your turn  $_position/${_sequence.length}',
              _Phase.over => 'Game over',
            },
            style: AppText.display(24),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Column(
                        children: [
                          for (final row in [
                            [0, 1],
                            [2, 3],
                          ])
                            Expanded(
                              child: Row(children: [
                                for (final i in row) Expanded(child: _pad(i)),
                              ]),
                            ),
                        ],
                      ),
                      Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.night,
                          border: Border.all(
                              color: Colors.white.withValues(alpha: .15),
                              width: 3),
                        ),
                        child: _phase == _Phase.ready
                            ? Pressable(
                                label: 'Start',
                                onTap: _start,
                                child: const Icon(Icons.play_arrow_rounded,
                                    size: 62, color: Colors.white),
                              )
                            : Center(
                                child: Text('$_score',
                                    style: AppText.display(40))),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pad(int index) {
    final color = _colors[index];
    final lit = _lit == index;
    const big = Radius.circular(120);
    const small = Radius.circular(18);
    return Semantics(
      button: true,
      label: _names[index],
      child: GestureDetector(
        key: ValueKey('pad$index'),
        onTapDown: (_) => _tap(index),
        child: AnimatedScale(
          scale: lit && !context.reduceMotion ? 1.03 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            margin: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: lit
                  ? Color.lerp(color, Colors.white, .5)
                  : Color.lerp(color, Colors.black, .25),
              borderRadius: BorderRadius.only(
                topLeft: index == 0 ? big : small,
                topRight: index == 1 ? big : small,
                bottomLeft: index == 2 ? big : small,
                bottomRight: index == 3 ? big : small,
              ),
              boxShadow: [
                BoxShadow(
                    color: color.withValues(alpha: lit ? .8 : 0),
                    blurRadius: 34),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
