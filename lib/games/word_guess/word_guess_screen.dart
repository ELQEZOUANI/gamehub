import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../core/speak.dart';
import '../../services/stats_service.dart';
import 'word_list.dart';

class WordGuessScreen extends StatefulWidget {
  /// Fixes the word in tests.
  final String? word;

  const WordGuessScreen({super.key, this.word});

  @override
  State<WordGuessScreen> createState() => _WordGuessScreenState();
}

class _WordGuessScreenState extends State<WordGuessScreen> {
  static const _maxLives = 6;
  static const _rows = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];

  final _random = math.Random();
  final Set<String> _guessed = {};
  String _word = '';
  String _category = '';
  int _lives = _maxLives;
  int _streak = 0;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    _pickWord();
  }

  void _pickWord() {
    final previous = _word;
    final categories = WordList.categories.keys.toList();
    do {
      _category = categories[_random.nextInt(categories.length)];
      final words = WordList.categories[_category]!;
      _word = words[_random.nextInt(words.length)];
    } while (_word == previous);
    _word = widget.word ?? _word;
    _guessed.clear();
    _lives = _maxLives;
    _over = false;
  }

  void _guess(String letter) {
    if (_over || !_guessed.add(letter)) return;
    final hit = _word.contains(letter);
    setState(() {
      if (!hit) _lives--;
    });
    final count = letter.allMatches(_word).length;
    speak(
        context,
        hit
            ? '$letter, yes${count > 1 ? ', $count times' : ''}'
            : '$letter, no. $_lives lives left');
    final won = _word.split('').every(_guessed.contains);
    if (won || _lives == 0) {
      setState(() => _over = true);
      unawaited(_end(won));
    } else {
      hit ? Fx.good() : Fx.bad();
    }
  }

  Future<void> _end(bool won) async {
    won ? Fx.good() : Fx.bad();
    _streak = won ? _streak + 1 : 0;
    final score = won ? _lives * _word.length : 0;
    final newBest = await GameResults.record(
      gameTitle: 'Word Guess',
      statId: StatsService.gameWordGuess,
      score: score,
    );
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    await showResultDialog(
      context,
      title: won ? 'You got it!' : 'Out of lives',
      message: won
          ? '$_word${_streak > 1 ? '  •  $_streak in a row' : ''}'
          : 'The word was $_word',
      score: score,
      best: StatsService().getBestScore(gameID: StatsService.gameWordGuess),
      newBest: newBest,
      celebrate: won,
      color: AppColors.coral,
      actions: [
        ResultAction('Next word', () => setState(_pickWord),
            icon: Icons.arrow_forward_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Word Guess',
      accent: AppColors.coral,
      child: Column(
        children: [
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(child: Text(_category, style: AppText.display(20))),
                Semantics(
                  label: '$_lives lives left',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      for (var i = 0; i < _maxLives; i++)
                        AnimatedScale(
                          scale: i < _lives ? 1 : .75,
                          duration: context.motion(250),
                          child: Icon(Icons.favorite_rounded,
                              size: 23,
                              color: i < _lives
                                  ? AppColors.coral
                                  : Colors.white.withValues(alpha: .18)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Semantics(
                label: 'Word: ${[
                  for (final letter in _word.split(''))
                    _over || _guessed.contains(letter) ? letter : 'blank',
                ].join(', ')}',
                excludeSemantics: true,
                child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    for (final letter in _word.split('')) _slot(letter),
                  ],
                ),
              ),
              ),
            ),
          ),
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LayoutBuilder(builder: (context, constraints) {
                final width = math.min(54.0, constraints.maxWidth / 10);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final letter in row.split(''))
                      SizedBox(
                          width: width, height: 54, child: _key(letter)),
                  ],
                );
              }),
            ),
        ],
      ),
    );
  }

  Widget _slot(String letter) {
    final known = _guessed.contains(letter);
    final shown = known || _over;
    return Container(
      width: 46,
      height: 58,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: shown ? Colors.white : Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .3), width: 2),
      ),
      child: AnimatedSwitcher(
        duration: context.motion(220),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Text(
          shown ? letter : '',
          key: ValueKey(shown),
          style: AppText.display(30,
              color: known ? AppColors.night : AppColors.coral),
        ),
      ),
    );
  }

  Widget _key(String letter) {
    final used = _guessed.contains(letter);
    final hit = used && _word.contains(letter);
    return Semantics(
      button: true,
      enabled: !used && !_over,
      label: letter,
      value: !used
          ? null
          : hit
              ? 'in the word'
              : 'not in the word',
      excludeSemantics: true,
      onTap: used || _over ? null : () => _guess(letter),
      child: GestureDetector(
        key: ValueKey('key$letter'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _guess(letter),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.5),
          child: AnimatedContainer(
            duration: context.motion(180),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hit
                  ? AppColors.teal
                  : used
                      ? Colors.white.withValues(alpha: .05)
                      : const Color(0xFF38427A),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(letter,
                style: AppText.display(20,
                    color: hit
                        ? AppColors.night
                        : Colors.white.withValues(alpha: used ? .3 : 1))),
          ),
        ),
      ),
    );
  }
}
