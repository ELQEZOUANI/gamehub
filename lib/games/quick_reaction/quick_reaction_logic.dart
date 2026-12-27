import 'dart:math';

enum CueType { color, word, shape }

enum CueShape { circle, square, triangle }

class Cue {
  final CueType type;

  /// Color that is drawn on screen.
  final String ink;

  /// Text shown for a word cue. It may name another color than [ink].
  final String word;
  final CueShape shape;

  const Cue(this.type, this.ink, {this.word = '', this.shape = CueShape.circle});

  /// Said by VoiceOver: exactly what can be seen.
  String get description => switch (type) {
        CueType.word => 'The word ${word.toLowerCase()}',
        CueType.color => '${ink.toLowerCase()} circle',
        CueType.shape => '${ink.toLowerCase()} ${shape.name}',
      };

  String get answer => type == CueType.word ? word : ink;

  String get instruction =>
      type == CueType.word ? 'Tap what the word SAYS' : 'Tap the COLOR you see';
}

class QuickReactionLogic {
  static const colors = ['RED', 'BLUE', 'GREEN', 'YELLOW'];

  final Random _random;

  QuickReactionLogic([Random? random]) : _random = random ?? Random();

  Cue nextCue(int level) {
    String color() => colors[_random.nextInt(colors.length)];
    final types = [
      CueType.color,
      CueType.word,
      if (level >= 3) CueType.shape,
    ];
    final type = types[_random.nextInt(types.length)];
    return Cue(type, color(),
        word: color(), shape: CueShape.values[_random.nextInt(3)]);
  }

  static const fastest = Duration(milliseconds: 900);

  static Duration timeLimit(int level) => Duration(
      milliseconds: max(fastest.inMilliseconds, 2400 - level * 80));

  /// Where the timer of the new cue starts after a pause, from 0 to 1.
  ///
  /// The time already used stays used, or pausing would be a way to think.
  /// Only the shortest time of the game is always left, so that a call does
  /// not end the run.
  static double resumeAt(double elapsed, Duration limit) => min(
      elapsed.clamp(0.0, 1.0),
      max(0.0, 1 - fastest.inMilliseconds / limit.inMilliseconds));

  /// 10 points, plus up to 5 for speed. [elapsed] goes from 0 (instant)
  /// to 1 (time is up).
  static int points(double elapsed) =>
      10 + ((1 - elapsed.clamp(0.0, 1.0)) * 5).round();
}
