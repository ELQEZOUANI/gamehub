import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../core/pause.dart';
import '../../services/stats_service.dart';
import 'sketch_game.dart';
import 'widgets/drawing_canvas.dart';

/// handover: "give the phone to X"; secret: X reads the word;
/// drawing: X draws and the others guess; scores: end of the game.
enum _Phase { handover, secret, drawing, turnOver, scores }

class DrawingScreen extends StatefulWidget {
  final List<String> players;
  final int totalRounds;
  final List<String> words;

  const DrawingScreen({
    super.key,
    required this.players,
    required this.totalRounds,
    required this.words,
  });

  @override
  State<DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends State<DrawingScreen>
    with PausesWhenInactive {
  static const _seconds = 75;
  static const _palette = [
    Color(0xFF20264A),
    Color(0xFFFF4D5E),
    Color(0xFFFF9F1C),
    Color(0xFF2FBF71),
    Color(0xFF3D8BFF),
    Color(0xFF9B5DE5),
  ];

  late SketchGame _game = _newGame();
  final _drawing = DrawingController();
  final _guess = TextEditingController();
  final _guessFocus = FocusNode();
  _Phase _phase = _Phase.handover;
  bool _paused = false;
  bool _asking = false;
  late final _clock = GameClock(() {
    setState(() => _timeLeft--);
    if (_timeLeft <= 0) {
      Fx.bad();
      _endTurn();
    }
  });
  int _timeLeft = _seconds;
  Color _color = _palette.first;
  bool _eraser = false;
  int? _guesser;
  String? _hint;
  String? _winnerName;

  SketchGame _newGame() => SketchGame(
        names: widget.players,
        totalRounds: widget.totalRounds,
        words: widget.words,
      );

  @override
  void dispose() {
    _clock.stop();
    _drawing.dispose();
    _guess.dispose();
    _guessFocus.dispose();
    super.dispose();
  }

  void _startDrawing() {
    _drawing.clear();
    _guess.clear();
    setState(() {
      _phase = _Phase.drawing;
      _timeLeft = _seconds;
      _hint = null;
      _winnerName = null;
      _eraser = false;
      _color = _palette.first;
      _guesser = _game.guesserIndexes.first;
    });
    _clock.restart();
  }

  @override
  void onAppInactive() {
    if (_phase != _Phase.drawing || _paused) return;
    _clock.stop();
    _guessFocus.unfocus();
    setState(() => _paused = true);
  }

  void _resume() {
    setState(() => _paused = false);
    _clock.resume();
  }

  /// Leaving throws away the scores of everyone, so it is asked first.
  Future<void> _askLeave() async {
    if (_asking) return;
    _asking = true;
    _clock.stop();
    final leave = await askConfirm(
      context,
      title: 'Leave this game?',
      message: 'The game is not finished and its scores will be lost.',
      confirm: 'Leave',
      cancel: 'Keep playing',
    );
    _asking = false;
    if (!mounted) return;
    if (leave) {
      Navigator.of(context).pop();
    } else if (_phase == _Phase.drawing && !_paused) {
      _clock.resume();
    }
  }

  void _submitGuess(String text) {
    if (_phase != _Phase.drawing || text.trim().isEmpty) return;
    final guesser = _guesser!;
    _guess.clear();
    if (_game.guess(guesser, text)) {
      Fx.good();
      _winnerName = _game.players[guesser].name;
      _endTurn();
    } else {
      Fx.bad();
      setState(() => _hint = '"${text.trim()}" is not it. Try again!');
      _guessFocus.requestFocus();
    }
  }

  void _endTurn() {
    _clock.stop();
    _guessFocus.unfocus();
    setState(() => _phase = _Phase.turnOver);
  }

  void _next() {
    if (_game.nextTurn()) {
      setState(() => _phase = _Phase.handover);
      return;
    }
    Fx.good();
    setState(() => _phase = _Phase.scores);
    unawaited(GameResults.record(
      gameTitle: 'Sketch It!',
      statId: StatsService.gameSketchIt,
      score: _game.ranking.first.score,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase == _Phase.scores,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_askLeave());
      },
      child: GameScaffold(
      title: _phase == _Phase.scores
          ? 'Final scores'
          : 'Round ${_game.round} of ${_game.totalRounds}',
      child: switch (_phase) {
        _Phase.handover => _message(
            icon: Icons.phone_iphone_rounded,
            title: 'Pass the phone to ${_game.drawer.name}',
            text: 'Everyone else, look away!',
            button: 'I\'m ${_game.drawer.name}',
            onTap: () => setState(() => _phase = _Phase.secret),
          ),
        _Phase.secret => _message(
            icon: Icons.visibility_off_rounded,
            title: _game.word,
            text: 'This is your secret word. Remember it, then draw it '
                'without letters or numbers.',
            button: 'Hide it and draw',
            onTap: _startDrawing,
          ),
        _Phase.drawing when _paused => PausedPanel(
            message: 'The drawing is hidden until you resume.',
            onResume: _resume),
        _Phase.drawing => _buildDrawing(),
        _Phase.turnOver => _buildTurnOver(),
        _Phase.scores => _buildScores(),
      },
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String text,
    required String button,
    required VoidCallback onTap,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: Panel(
          padding: const EdgeInsets.all(26),
          tint: AppColors.violet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 60, color: AppColors.gold),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center, style: AppText.display(30)),
              const SizedBox(height: 10),
              Text(text,
                  textAlign: TextAlign.center,
                  style: AppText.body(15, color: AppColors.muted)),
              const SizedBox(height: 26),
              BigButton(label: button, onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawing() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${_game.drawer.name} is drawing',
                  overflow: TextOverflow.ellipsis, style: AppText.display(18)),
            ),
            Icon(Icons.timer_outlined,
                color: _timeLeft <= 10 ? AppColors.coral : AppColors.muted),
            const SizedBox(width: 4),
            Text('$_timeLeft',
                style: AppText.display(22,
                    color: _timeLeft <= 10 ? AppColors.coral : Colors.white)),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: DrawingCanvas(
              controller: _drawing,
              color: _eraser ? Colors.white : _color,
              strokeWidth: _eraser ? .09 : .017,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _buildTools(),
        const SizedBox(height: 10),
        if (_game.players.length > 2) ...[
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final i in _game.guesserIndexes)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_game.players[i].name),
                      selected: _guesser == i,
                      labelStyle: AppText.body(14, weight: FontWeight.w600),
                      checkmarkColor: Colors.white,
                      selectedColor: AppColors.violet,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: .15)),
                      onSelected: (_) => setState(() => _guesser = i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: _guess,
          focusNode: _guessFocus,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.send,
          onSubmitted: _submitGuess,
          style: AppText.body(16, color: AppColors.night),
          decoration: InputDecoration(
            isDense: true,
            hintText:
                _hint ?? '${_game.players[_guesser!].name}, what is it?',
            hintStyle: AppText.body(15,
                color: _hint == null
                    ? const Color(0xFF6B7396)
                    : const Color(0xFFC62839)),
            filled: true,
            fillColor: Colors.white,
            suffixIcon: IconButton(
              tooltip: 'Send guess',
              icon: const Icon(Icons.send_rounded, color: Color(0xFF5546D6)),
              onPressed: () => _submitGuess(_guess.text),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTools() {
    return FittedBox(
      child: Row(
        children: [
          for (final color in _palette)
            Semantics(
              button: true,
              label: 'Color ${_palette.indexOf(color) + 1}',
              child: GestureDetector(
                onTap: () => setState(() {
                  _color = color;
                  _eraser = false;
                }),
                child: AnimatedContainer(
                  duration: context.motion(150),
                  width: 36,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(
                          alpha: !_eraser && color == _color ? 1 : .3),
                      width: !_eraser && color == _color ? 4 : 1.5,
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Eraser',
            isSelected: _eraser,
            icon: Icon(Icons.auto_fix_normal_rounded,
                color: _eraser ? AppColors.gold : Colors.white),
            onPressed: () => setState(() => _eraser = true),
          ),
          IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo_rounded),
              onPressed: _drawing.undo),
          IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _drawing.clear),
        ],
      ),
    );
  }

  Widget _buildTurnOver() {
    return Column(
      children: [
        Text(_winnerName == null ? 'Time\'s up!' : '$_winnerName got it!',
            style: AppText.display(28)),
        const SizedBox(height: 4),
        Text('The word was "${_game.word}"',
            style: AppText.body(16, color: AppColors.muted)),
        const SizedBox(height: 14),
        Expanded(
          child: Center(
            child: DrawingCanvas(
                controller: _drawing,
                color: _color,
                strokeWidth: .017,
                enabled: false),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          [for (final p in _game.players) '${p.name}: ${p.score}'].join('   •   '),
          textAlign: TextAlign.center,
          style: AppText.body(14, weight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: BigButton(
              label: 'Continue',
              icon: Icons.arrow_forward_rounded,
              onTap: _next),
        ),
      ],
    );
  }

  Widget _buildScores() {
    final ranking = _game.ranking;
    return ListView(
      children: [
        const Icon(Icons.emoji_events_rounded, size: 84, color: AppColors.gold),
        const SizedBox(height: 14),
        for (final player in ranking)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              // Equal scores share the first place.
              tint: player.score == ranking.first.score && player.score > 0
                  ? AppColors.gold
                  : null,
              child: Row(
                children: [
                  Expanded(child: Text(player.name, style: AppText.display(20))),
                  Text('${player.score}', style: AppText.display(26)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        BigButton(
          label: 'Play again',
          icon: Icons.replay_rounded,
          onTap: () => setState(() {
            _game = _newGame();
            _phase = _Phase.handover;
          }),
        ),
        const SizedBox(height: 10),
        BigButton(
            label: 'Done',
            secondary: true,
            onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
