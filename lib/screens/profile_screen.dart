import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/cosmic.dart';
import '../core/game_catalog.dart';
import '../core/game_icon.dart';
import '../services/stats_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _faces = [
    '😀', '😃', '😄', '😁', '😆', '😅', '😂', '🙂', //
    '😊', '😇', '😉', '😎', '😍', '🤩', '😘', '😗',
    '😚', '😙', '🤗', '🤠', '🥳', '🤓', '🤖', '👽',
  ];

  final _stats = StatsService();
  String _name = 'Player';
  String _avatar = '😊';

  @override
  void initState() {
    super.initState();
    _stats.addListener(_load);
    unawaited(_stats.initialize());
    unawaited(_load());
  }

  @override
  void dispose() {
    _stats.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final name = await _stats.getUserName();
    final avatar = await _stats.getUserAvatarEmoji();
    if (!mounted) return;
    setState(() {
      _name = name;
      _avatar = avatar;
    });
  }

  Future<void> _pickAvatar() async {
    final face = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            children: [
              Text('Choose your avatar', style: AppText.display(20)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final face in _faces)
                    Pressable(
                      onTap: () => Navigator.of(sheet).pop(face),
                      child: Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white
                              .withValues(alpha: face == _avatar ? .28 : .08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child:
                            Text(face,
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(fontSize: 27)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (face != null) await _stats.setUserAvatarEmoji(face);
  }

  Future<void> _editName() async {
    var text = _name;
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.surface,
        title: Text('Your name', style: AppText.display(22)),
        content: TextFormField(
          initialValue: _name,
          autofocus: true,
          maxLength: 20,
          textCapitalization: TextCapitalization.words,
          onChanged: (value) => text = value,
          onFieldSubmitted: (value) => Navigator.of(dialog).pop(value),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(dialog).pop(text),
              child: const Text('Save')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await _stats.setUserName(name.trim());
    }
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.surface,
        title: Text('Reset all stats?', style: AppText.display(22)),
        content: const Text('Your scores, wins, level and streak will be '
            'erased. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: AppColors.night),
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Reset')),
        ],
      ),
    );
    if (confirmed ?? false) await _stats.resetAllStats();
  }

  @override
  Widget build(BuildContext context) {
    final level = _stats.levelProgress;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              Center(
                child: Pressable(
                  onTap: _pickAvatar,
                  label: 'Change avatar',
                  child: Container(
                    width: 104,
                    height: 104,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          colors: [AppColors.violet, AppColors.sky]),
                    ),
                    // A picture in a circle: it does not grow with the text.
                    child: Text(_avatar,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(fontSize: 58)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(width: 44),
                  Flexible(
                    child: Text(_name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.display(28)),
                  ),
                  IconButton(
                    tooltip: 'Edit name',
                    onPressed: _editName,
                    icon: const Icon(Icons.edit_rounded,
                        size: 20, color: AppColors.muted),
                  ),
                ],
              ),
              Text('Level ${level.level}  •  ${level.current}/${level.needed} XP',
                  textAlign: TextAlign.center,
                  style: AppText.body(14, color: AppColors.muted)),
              const SizedBox(height: 18),
              StatRow([
                StatPill(label: 'GAMES', value: '${_stats.totalGamesPlayed}'),
                StatPill(
                    label: 'WINS',
                    value: '${_stats.totalWins}',
                    color: AppColors.teal),
                StatPill(
                    label: 'WIN RATE',
                    value: '${_stats.winRate.round()}%',
                    color: AppColors.sky),
                StatPill(
                    label: 'DAY STREAK',
                    value: '${_stats.dayStreak}',
                    color: AppColors.gold),
              ]),
              const SizedBox(height: 6),
              Text('Wins count Tic-Tac-Toe and Rock Paper Scissors vs the bot',
                  textAlign: TextAlign.center,
                  style: AppText.body(12, color: AppColors.muted)),
              const SizedBox(height: 18),
              for (final game in gameCatalog) _gameRow(game),
              const SizedBox(height: 8),
              BigButton(
                  label: 'Reset stats',
                  icon: Icons.restart_alt_rounded,
                  secondary: true,
                  onTap: _reset),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gameRow(GameInfo game) {
    final played = game.gamesPlayed;
    final average = _stats
        .getAverageScore(gameID: game.statIds.keys.first)
        .round();
    final String details;
    if (played == 0) {
      details = 'Not played yet';
    } else if (game.statIds.length > 1) {
      details = [
        for (final MapEntry(key: id, value: name) in game.statIds.entries)
          '$name: ${_stats.getBestScore(gameID: id)}',
      ].join('   ');
    } else if (game.countsWins) {
      details = '$played played  •  '
          '${(game.best / played * 100).round()}% won';
    } else {
      details = '$played played  •  average $average';
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            GameIcon(kind: game.icon, from: game.from, to: game.to, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(game.title, style: AppText.display(17)),
                  Text(details,
                      style: AppText.body(12, color: AppColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(played == 0 && game.best == 0 ? '–' : '${game.best}',
                style: AppText.display(22,
                    color: Color.lerp(game.from, Colors.white, .3)!)),
          ],
        ),
      ),
    );
  }
}
