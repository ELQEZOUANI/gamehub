import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/cosmic.dart';
import '../core/game_catalog.dart';
import '../core/game_icon.dart';
import '../core/motion.dart';
import '../services/stats_service.dart';

class AllGamesScreen extends StatefulWidget {
  const AllGamesScreen({super.key});

  @override
  State<AllGamesScreen> createState() => _AllGamesScreenState();
}

class _AllGamesScreenState extends State<AllGamesScreen>
    with IdleLoop {
  @override
  Duration get loopPeriod => const Duration(seconds: 4);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListenableBuilder(
            listenable: StatsService(),
            builder: (context, _) => CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('All games', style: AppText.display(30)),
                        Text('${gameCatalog.length} games, no waiting',
                            style: AppText.body(14, color: AppColors.muted)),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      mainAxisExtent: 146 +
                          MediaQuery.textScalerOf(context).scale(58),
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                    ),
                    itemCount: gameCatalog.length,
                    itemBuilder: (_, i) => _tile(gameCatalog[i]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(GameInfo game) {
    return Pressable(
      onTap: () => openGame(context, game),
      label: '${game.title}, ${game.subtitle}, ${game.bestLabel}',
      child: Panel(
        tint: game.from,
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GameIcon(
                kind: game.icon,
                from: game.from,
                to: game.to,
                size: 88,
                animation: loop),
            const SizedBox(height: 14),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(game.title, style: AppText.display(18))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(game.subtitle,
                  style: AppText.body(12, color: AppColors.muted)),
            ),
            const SizedBox(height: 4),
            Text(game.bestLabel,
                style: AppText.body(12,
                    weight: FontWeight.w700,
                    color: Color.lerp(game.from, Colors.white, .35)!)),
          ],
        ),
      ),
    );
  }
}
