import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import 'game_2048_screen.dart';
import 'logic/game_2048.dart';

class LevelSelection2048Screen extends StatelessWidget {
  const LevelSelection2048Screen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget option(int size, String name, Color color) => ChoiceTile(
          title: name,
          subtitle: '$size × $size  •  Reach ${Game2048.targetFor(size)}',
          color: color,
          leading: _MiniGrid(size: size, color: color),
          onTap: () => Navigator.of(context)
              .push(gameRoute(Game2048Screen(gridSize: size))),
        );

    return GameScaffold(
      title: '2048',
      isMenu: true,
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Text('Choose your board', style: AppText.display(26)),
              const SizedBox(height: 6),
              Text('Slide equal tiles together to merge them',
                  textAlign: TextAlign.center,
                  style: AppText.body(14, color: AppColors.muted)),
              const SizedBox(height: 24),
              option(3, 'Mini', AppColors.teal),
              option(4, 'Classic', AppColors.violet),
              option(5, 'Big', AppColors.coral),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniGrid extends StatelessWidget {
  final int size;
  final Color color;

  const _MiniGrid({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var r = 0; r < size; r++)
          Expanded(
            child: Row(
              children: [
                for (var c = 0; c < size; c++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        color: color.withValues(
                            alpha: (r + c) % 3 == 0 ? 1 : .45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
