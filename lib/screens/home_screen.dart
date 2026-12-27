import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/cosmic.dart';
import '../core/game_catalog.dart';
import '../core/game_icon.dart';
import '../core/motion.dart';
import '../core/saved_games.dart';
import '../models/mission.dart';
import '../models/mission_type.dart';
import '../services/game_prefs_service.dart';
import '../services/mission_service.dart';
import '../services/stats_service.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onSeeAll;

  const HomeScreen({super.key, required this.onSeeAll});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with IdleLoop {
  @override
  Duration get loopPeriod => const Duration(seconds: 4);

  final _stats = StatsService();
  final _missions = MissionService();
  late final _changes = Listenable.merge([_stats, _missions]);

  String _name = 'Player';
  String _avatar = '😊';
  GameInfo _daily = gameCatalog.first;
  GameInfo? _last;

  /// Opens the unfinished game of [_last], if there is one.
  WidgetBuilder? _resume;

  @override
  void initState() {
    super.initState();
    // Name, avatar and streak changes all come through the statistics.
    _changes.addListener(_load);
    unawaited(_missions.initialize());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Coming back to this tab: another one may have opened a game.
    if (TickerMode.valuesOf(context).enabled) unawaited(_load());
  }

  @override
  void dispose() {
    _changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final name = await _stats.getUserName();
    final avatar = await _stats.getUserAvatarEmoji();
    final last = await GamePrefsService.getLastPlayedGame();
    final daily = await GamePrefsService.getDailyChallengeGame(
        [for (final game in gameCatalog) game.title]);
    final resume = await SavedGames.resume(last);
    if (!mounted) return;
    setState(() {
      _resume = resume;
      _name = name;
      _avatar = avatar;
      _last = findGame(last);
      _daily = findGame(daily) ?? gameCatalog.first;
    });
  }

  Future<void> _open(GameInfo game, {WidgetBuilder? resume}) async {
    await openGame(context, game, resume: resume);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildFeatured(),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                      child: Text('Quick play', style: AppText.display(22))),
                  TextButton(
                    onPressed: widget.onSeeAll,
                    child: Text('See all',
                        style: AppText.body(14,
                            color: AppColors.teal, weight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _buildQuickPlay(),
              const SizedBox(height: 22),
              Text('Today\'s missions', style: AppText.display(22)),
              const SizedBox(height: 10),
              for (final mission in _missions.dailyMissions) _mission(mission),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final level = _stats.levelProgress;
    return Panel(
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient:
                  LinearGradient(colors: [AppColors.violet, AppColors.sky]),
            ),
            // A picture in a circle: it does not grow with the text.
                    child: Text(_avatar,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(fontSize: 30)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hi, $_name!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.display(21)),
                const SizedBox(height: 7),
                _Bar(level.current / level.needed, AppColors.teal),
                const SizedBox(height: 5),
                Text(
                    'Level ${level.level}  •  '
                    '${level.current}/${level.needed} XP',
                    style: AppText.body(12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            label: '${_stats.dayStreak} day streak',
            excludeSemantics: true,
            child: Column(
              children: [
                Icon(Icons.local_fire_department_rounded,
                    size: 30,
                    color: _stats.dayStreak > 0
                        ? AppColors.gold
                        : Colors.white.withValues(alpha: .3)),
                Text('${_stats.dayStreak}', style: AppText.display(18)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatured() {
    return Pressable(
      onTap: () => _open(_daily),
      label: 'Game of the day, ${_daily.title}',
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            // Darkened so that white text stays readable on every color.
            colors: [
              Color.lerp(_daily.from, Colors.black, .48)!,
              Color.lerp(_daily.to, Colors.black, .58)!,
            ],
          ),
          border: Border.all(color: _daily.from.withValues(alpha: .5)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GAME OF THE DAY',
                      style: AppText.body(12,
                          weight: FontWeight.w700,
                          color: Color.lerp(_daily.from, Colors.white, .4)!)),
                  const SizedBox(height: 4),
                  Text(_daily.title, style: AppText.display(27)),
                  Text(_daily.subtitle, style: AppText.body(14)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14)),
                    child: Text('Play now',
                        style: AppText.display(16, color: AppColors.night)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            GameIcon(
                kind: _daily.icon,
                from: _daily.from,
                to: _daily.to,
                size: 112,
                animation: loop),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickPlay() {
    final games = [
      // The game of the day has its own card, unless there is one to finish.
      if (_last != null && (_last != _daily || _resume != null)) _last!,
      for (final game in gameCatalog)
        if (game != _last && game != _daily) game,
    ].take(6).toList();
    return SizedBox(
      height: 100 + MediaQuery.textScalerOf(context).scale(24),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: games.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, i) {
          final game = games[i];
          final resume = game == _last ? _resume : null;
          return Pressable(
            onTap: () => _open(game, resume: resume),
            label: resume != null ? 'Continue ${game.title}' : game.title,
            child: SizedBox(
              width: 82,
              child: Column(
                children: [
                  GameIcon(
                      kind: game.icon,
                      from: game.from,
                      to: game.to,
                      size: 78,
                      animation: loop),
                  const SizedBox(height: 9),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(resume != null ? 'Continue' : game.title,
                        style: AppText.body(12,
                            weight: FontWeight.w600,
                            color: resume != null
                                ? AppColors.teal
                                : Colors.white)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mission(Mission mission) {
    final icon = switch (mission.type.type) {
      MissionType.playGamesInARow => Icons.sports_esports_rounded,
      MissionType.beatPersonalBest => Icons.emoji_events_rounded,
      MissionType.tryNewGame => Icons.explore_rounded,
    };
    final done = mission.isCompleted;
    final color = done ? AppColors.teal : AppColors.gold;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        tint: done ? AppColors.teal : null,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(done ? Icons.check_circle_rounded : icon,
                size: 30, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mission.description,
                      style: AppText.body(14, weight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _Bar(mission.progressPercentage, color),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(mission.progressText,
                style: AppText.display(15, color: color)),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double value;
  final Color color;

  const _Bar(this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: context.motion(600),
      curve: Curves.easeOutCubic,
      builder: (_, t, __) => ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: t,
          minHeight: 7,
          color: color,
          backgroundColor: Colors.white.withValues(alpha: .12),
        ),
      ),
    );
  }
}
