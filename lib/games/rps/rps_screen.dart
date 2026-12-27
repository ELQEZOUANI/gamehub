import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_icon.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../services/stats_service.dart';

enum RpsResult { win, lose, draw }

RpsResult judgeRps(RpsShape player, RpsShape bot) {
  if (player == bot) return RpsResult.draw;
  // Each shape beats the one before it: paper > rock, scissors > paper.
  return player.index == (bot.index + 1) % 3 ? RpsResult.win : RpsResult.lose;
}

class RpsScreen extends StatefulWidget {
  const RpsScreen({super.key});

  @override
  State<RpsScreen> createState() => _RpsScreenState();
}

class _RpsScreenState extends State<RpsScreen>
    with SingleTickerProviderStateMixin {
  static const _colors = {
    RpsShape.rock: Color(0xFF9AA6C8),
    RpsShape.paper: AppColors.sky,
    RpsShape.scissors: AppColors.coral,
  };
  static const _names = {
    RpsShape.rock: 'Rock',
    RpsShape.paper: 'Paper',
    RpsShape.scissors: 'Scissors',
  };

  final _random = Random();
  late final _shake = AnimationController(
      vsync: this,
      // The wait before the result stays the same with Reduce Motion.
      animationBehavior: AnimationBehavior.preserve,
      duration: const Duration(milliseconds: 750));
  RpsShape? _player;
  RpsShape? _bot;
  RpsResult? _result;
  int _wins = 0, _losses = 0, _draws = 0;

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _play(RpsShape shape) {
    if (_shake.isAnimating) return;
    Fx.click();
    setState(() {
      _player = shape;
      _bot = null;
      _result = null;
    });
    _shake.forward(from: 0).whenComplete(() {
      if (!mounted || !_shake.isCompleted) return;
      final bot = RpsShape.values[_random.nextInt(3)];
      final result = judgeRps(shape, bot);
      setState(() {
        _bot = bot;
        _result = result;
        switch (result) {
          case RpsResult.win:
            _wins++;
          case RpsResult.lose:
            _losses++;
          case RpsResult.draw:
            _draws++;
        }
      });
      result == RpsResult.win ? Fx.good() : Fx.move();
      unawaited(GameResults.record(
        gameTitle: 'Rock Paper Scissors',
        statId: StatsService.gameRockPaperScissors,
        score: result == RpsResult.win ? 1 : 0,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final (message, color) = switch (_result) {
      RpsResult.win => ('You win!', AppColors.teal),
      RpsResult.lose => ('Bot wins', AppColors.coral),
      RpsResult.draw => ('Draw', AppColors.gold),
      null => (
          _player == null ? 'Choose your move' : 'Rock, paper, scissors…',
          Colors.white
        ),
    };
    return GameScaffold(
      title: 'Rock Paper Scissors',
      accent: AppColors.teal,
      child: Column(
        children: [
          StatRow([
            StatPill(label: 'WINS', value: '$_wins', color: AppColors.teal),
            StatPill(label: 'DRAWS', value: '$_draws', color: AppColors.gold),
            StatPill(label: 'LOSSES', value: '$_losses', color: AppColors.coral),
          ]),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: FittedBox(
                    key: ValueKey(message),
                    child: Text(message,
                        style: AppText.display(32, color: color)),
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                        child: _hand('You', _player, _result == RpsResult.win)),
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text('VS',
                          style: AppText.display(20, color: AppColors.muted)),
                    ),
                    Expanded(
                        child: _hand('Bot', _bot, _result == RpsResult.lose)),
                  ],
                ),
              ],
            ),
          ),
          Row(
            children: [
              for (final shape in RpsShape.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Pressable(
                      onTap: () => _play(shape),
                      label: _names[shape],
                      child: Panel(
                        tint: _colors[shape],
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          children: [
                            RpsGlyph(shape: shape, color: _colors[shape]!),
                            const SizedBox(height: 8),
                            FittedBox(
                              child: Text(_names[shape]!,
                                  style: AppText.display(16)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _hand(String label, RpsShape? shape, bool winner) {
    return Column(
      children: [
        Text(label, style: AppText.body(15, color: AppColors.muted)),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _shake,
          builder: (_, child) => Transform.translate(
            offset: context.reduceMotion
                ? Offset.zero
                : Offset(0, -sin(_shake.value * 3 * pi).abs() * 18),
            child: child,
          ),
          child: AnimatedScale(
            scale: winner ? 1.1 : 1,
            duration: context.motion(300),
            curve: Curves.easeOutBack,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surface,
                border: Border.all(
                  color: winner
                      ? AppColors.teal
                      : Colors.white.withValues(alpha: .15),
                  width: winner ? 4 : 2,
                ),
              ),
              child: Center(
                child: shape == null
                    ? Text('?',
                        style: AppText.display(44, color: AppColors.muted))
                    : RpsGlyph(shape: shape, color: _colors[shape]!, size: 66),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
