import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import 'logic/models.dart';
import 'tic_tac_toe_screen.dart';

class ModeSelectionScreen extends StatelessWidget {
  const ModeSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget option(String title, String subtitle, IconData icon, Color color,
            GameMode mode, [BotDifficulty? difficulty]) =>
        ChoiceTile(
          title: title,
          subtitle: subtitle,
          color: color,
          leading:
              Icon(icon, size: 38, color: Color.lerp(color, Colors.white, .3)),
          onTap: () => Navigator.of(context).push(gameRoute(
              TicTacToeScreen(mode: mode, difficulty: difficulty))),
        );

    return GameScaffold(
      title: 'Tic-Tac-Toe',
      accent: AppColors.coral,
      isMenu: true,
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Text('Who are you playing?', style: AppText.display(26)),
              const SizedBox(height: 22),
              option('Easy bot', 'Plays at random', Icons.smart_toy_outlined,
                  AppColors.teal, GameMode.playerVsBot, BotDifficulty.easy),
              option('Medium bot', 'Blocks and attacks', Icons.smart_toy_rounded,
                  AppColors.gold, GameMode.playerVsBot, BotDifficulty.medium),
              option('Hard bot', 'Never loses. Can you draw?',
                  Icons.psychology_rounded, AppColors.coral,
                  GameMode.playerVsBot, BotDifficulty.hard),
              option('2 players', 'Share this device', Icons.people_alt_rounded,
                  AppColors.sky, GameMode.playerVsPlayer),
            ],
          ),
        ),
      ),
    );
  }
}
