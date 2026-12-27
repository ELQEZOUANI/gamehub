import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/motion.dart';
import 'drawing_screen.dart';
import 'word_list.dart';

class SketchItSetupScreen extends StatefulWidget {
  const SketchItSetupScreen({super.key});

  @override
  State<SketchItSetupScreen> createState() => _SketchItSetupScreenState();
}

class _SketchItSetupScreenState extends State<SketchItSetupScreen> {
  static const _maxPlayers = 6;

  final List<TextEditingController> _players = [
    TextEditingController(text: 'Player 1'),
    TextEditingController(text: 'Player 2'),
  ];
  int _rounds = 2;
  String _difficulty = 'Easy';

  @override
  void dispose() {
    for (final player in _players) {
      player.dispose();
    }
    super.dispose();
  }

  /// The first "Player n" that nobody uses, also after one was removed.
  String _freeName() {
    final used = {
      for (final player in _players) player.text.trim().toLowerCase(),
    };
    var n = 1;
    while (used.contains('player $n')) {
      n++;
    }
    return 'Player $n';
  }

  void _start() {
    final names = [
      for (final player in _players)
        if (player.text.trim().isNotEmpty) player.text.trim(),
    ];
    if (names.length < 2) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('Enter at least 2 player names')));
      return;
    }
    Navigator.of(context).push(gameRoute(DrawingScreen(
      players: names,
      totalRounds: _rounds,
      words: WordList.words[_difficulty]!,
    )));
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Sketch It!',
      isMenu: true,
      child: ListView(
        children: [
          Text('One draws, the others guess. Pass the phone around!',
              textAlign: TextAlign.center,
              style: AppText.body(14, color: AppColors.muted)),
          const SizedBox(height: 16),
          for (var i = 0; i < _players.length; i++) _playerField(i),
          if (_players.length < _maxPlayers)
            TextButton.icon(
              onPressed: () => setState(
                  () => _players.add(TextEditingController(text: _freeName()))),
              icon: const Icon(Icons.add_circle_outline_rounded,
                  color: AppColors.teal),
              label: Text('Add player',
                  style: AppText.body(15, color: AppColors.teal)),
            ),
          const SizedBox(height: 8),
          Panel(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Rounds', style: AppText.display(18))),
                    RoundIconButton(
                        icon: Icons.remove_rounded,
                        label: 'Fewer rounds',
                        onTap: _rounds > 1
                            ? () => setState(() => _rounds--)
                            : null),
                    SizedBox(
                      width: 48,
                      child: Text('$_rounds',
                          textAlign: TextAlign.center,
                          style: AppText.display(24)),
                    ),
                    RoundIconButton(
                        icon: Icons.add_rounded,
                        label: 'More rounds',
                        onTap: _rounds < 10
                            ? () => setState(() => _rounds++)
                            : null),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final level in WordList.words.keys)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Pressable(
                            label: '$level words',
                            onTap: () => setState(() => _difficulty = level),
                            child: AnimatedContainer(
                              duration: context.motion(180),
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: level == _difficulty
                                    ? AppColors.violet
                                    : Colors.white.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(level,
                                    style: AppText.body(14,
                                        weight: FontWeight.w600)),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          BigButton(
              label: 'Start game',
              icon: Icons.brush_rounded,
              color: AppColors.violet,
              onTap: _start),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _playerField(int index) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _players[index],
        maxLength: 14,
        textCapitalization: TextCapitalization.words,
        style: AppText.body(16),
        decoration: InputDecoration(
          counterText: '',
          hintText: 'Player ${index + 1}',
          prefixIcon: const Icon(Icons.person_rounded, color: AppColors.teal),
          suffixIcon: _players.length > 2
              ? IconButton(
                  tooltip: 'Remove player',
                  icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                  onPressed: () =>
                      setState(() => _players.removeAt(index).dispose()),
                )
              : null,
          filled: true,
          fillColor: Colors.white.withValues(alpha: .08),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
