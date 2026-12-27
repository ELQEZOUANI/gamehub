import 'dart:math';

class SketchPlayer {
  final String name;
  int score = 0;

  SketchPlayer(this.name);
}

/// Turns and scores of Sketch It!, without any UI.
class SketchGame {
  final List<SketchPlayer> players;
  final int totalRounds;
  final List<String> _words;
  final Random _random;
  final List<String> _unused = [];

  int round = 1;
  int drawerIndex = 0;
  String word = '';

  SketchGame({
    required List<String> names,
    required this.totalRounds,
    required List<String> words,
    Random? random,
  })  : players = [for (final n in uniqueNames(names)) SketchPlayer(n)],
        _words = words,
        _random = random ?? Random() {
    _pickWord();
  }

  SketchPlayer get drawer => players[drawerIndex];

  /// Everyone but the drawer, by position: names alone could be ambiguous.
  List<int> get guesserIndexes => [
        for (var i = 0; i < players.length; i++)
          if (i != drawerIndex) i,
      ];

  /// Best players first.
  List<SketchPlayer> get ranking =>
      [...players]..sort((a, b) => b.score.compareTo(a.score));

  /// "Ali, Ali" becomes "Ali, Ali 2".
  static List<String> uniqueNames(List<String> names) {
    final used = <String>{};
    return [
      for (final name in names)
        () {
          var candidate = name;
          for (var n = 2; !used.add(candidate.toLowerCase()); n++) {
            candidate = '$name $n';
          }
          return candidate;
        }(),
    ];
  }

  static String _normalize(String text) =>
      text.toLowerCase().replaceAll(RegExp(r'\s+'), '');

  /// Checks a guess and gives the points when it is right.
  bool guess(int guesserIndex, String text) {
    if (guesserIndex == drawerIndex) return false;
    if (_normalize(text) != _normalize(word)) return false;
    players[guesserIndex].score += 10;
    drawer.score += 5;
    return true;
  }

  /// Moves on to the next drawer. Returns false when the game is finished.
  bool nextTurn() {
    if (drawerIndex + 1 < players.length) {
      drawerIndex++;
    } else if (round < totalRounds) {
      round++;
      drawerIndex = 0;
    } else {
      return false;
    }
    _pickWord();
    return true;
  }

  void _pickWord() {
    // Every word comes up once before any is repeated.
    if (_unused.isEmpty) _unused.addAll([..._words]..shuffle(_random));
    word = _unused.removeLast();
  }
}
