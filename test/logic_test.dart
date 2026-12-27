import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gameapp/core/game_icon.dart';
import 'package:gameapp/games/2048/logic/game_2048.dart';
import 'package:gameapp/games/quick_reaction/quick_reaction_logic.dart';
import 'package:gameapp/games/rps/rps_screen.dart';
import 'package:gameapp/games/sketch_it/sketch_game.dart';
import 'package:gameapp/games/snake/snake_game.dart';
import 'package:gameapp/games/sudoku/sudoku_generator.dart';
import 'package:gameapp/games/tic_tac_toe/logic/models.dart';
import 'package:gameapp/games/tic_tac_toe/logic/tic_tac_toe_logic.dart';
import 'package:gameapp/games/tower_builder/tower_game.dart';

void main() {
  group('2048', () {
    test('each tile merges once per move', () {
      final game = Game2048(4)
        ..load([
          [2, 2, 2, 2],
          [4, 4, 8, 0],
          [0, 0, 0, 0],
          [2, 0, 0, 2],
        ]);
      expect(game.move(MoveDirection.left), 4 + 4 + 8 + 4);
      expect(game.grid, [
        [4, 4, 0, 0],
        [8, 8, 0, 0],
        [0, 0, 0, 0],
        [4, 0, 0, 0],
      ]);
    });

    test('a move that changes nothing is not a move', () {
      final game = Game2048(3)
        ..load([
          [2, 4, 8],
          [0, 0, 0],
          [0, 0, 0],
        ]);
      expect(game.move(MoveDirection.up), isNull);
      expect(game.isOver, isFalse);
    });

    test('the target fits the board size', () {
      expect(Game2048(3).target, 256);
      expect(Game2048(4).target, 2048);
    });

    test('a full board without pairs is over', () {
      final game = Game2048(3)
        ..load([
          [2, 4, 2],
          [4, 2, 4],
          [2, 4, 2],
        ]);
      expect(game.isOver, isTrue);
    });
  });

  group('Tic-Tac-Toe', () {
    test('the hard bot never loses', () {
      void play(List<String> board) {
        for (var i = 0; i < 9; i++) {
          if (board[i].isNotEmpty) continue;
          final next = [...board]..[i] = 'X';
          expect(TicTacToeLogic.winner(next), isNot('X'), reason: '$next');
          if (!next.contains('')) continue;
          next[TicTacToeLogic.botMove(next, BotDifficulty.hard, Random(1))] =
              'O';
          if (TicTacToeLogic.winner(next) == null) play(next);
        }
      }

      play(List.filled(9, ''));
    });

    test('the medium bot blocks', () {
      final board = ['X', 'X', '', '', 'O', '', '', '', ''];
      expect(TicTacToeLogic.botMove(board, BotDifficulty.medium, Random(1)), 2);
    });
  });

  test('Rock Paper Scissors rules', () {
    expect(judgeRps(RpsShape.rock, RpsShape.scissors), RpsResult.win);
    expect(judgeRps(RpsShape.paper, RpsShape.scissors), RpsResult.lose);
    expect(judgeRps(RpsShape.paper, RpsShape.paper), RpsResult.draw);
  });

  test('Quick Reaction gives more points to faster answers', () {
    expect(QuickReactionLogic.points(0), 15);
    expect(QuickReactionLogic.points(1), 10);
    expect(const Cue(CueType.word, 'RED', word: 'BLUE').answer, 'BLUE');
    expect(const Cue(CueType.shape, 'RED', word: 'BLUE').answer, 'RED');
  });

  group('Snake', () {
    test('two quick turns cannot reverse it', () {
      final game = SnakeGame()
        ..turn(SnakeDirection.left)
        ..turn(SnakeDirection.up)
        ..turn(SnakeDirection.left)
        ..step();
      expect(game.direction, SnakeDirection.up);
      game.step();
      expect(game.direction, SnakeDirection.left);
      expect(game.isOver, isFalse);
    });

    test('eating makes it longer and scores', () {
      final game = SnakeGame()..food = const Point(7, 8);
      expect(game.step(), isTrue);
      expect(game.score, 10);
      expect(game.body, hasLength(4));
      expect(game.body, isNot(contains(game.food)));
    });

    test('walls end the game, following the tail does not', () {
      final game = SnakeGame()..food = const Point(0, 0);
      for (var i = 0; i < 20; i++) {
        game.step();
      }
      expect(game.isOver, isTrue);
      expect(game.body.first.x, SnakeGame.size - 1);

      final loop = SnakeGame()
        ..food = const Point(0, 0)
        ..body = const [Point(5, 5), Point(6, 5), Point(6, 6), Point(5, 6)]
        ..direction = SnakeDirection.left
        ..turn(SnakeDirection.down)
        ..step();
      expect(loop.isOver, isFalse);
    });
  });

  group('Sudoku', () {
    test('every difficulty has one solution', () {
      for (final difficulty in SudokuDifficulty.values) {
        for (var seed = 0; seed < 8; seed++) {
          final puzzle =
              SudokuGenerator.generate(clues: difficulty.clues, seed: seed);
          final given = puzzle.clues.where((v) => v != 0).length;
          expect(given, inInclusiveRange(difficulty.clues, difficulty.clues + 3));
          expect(SudokuGenerator.countSolutions(puzzle.clues), 1);
          expect(SudokuGenerator.countSolutions(puzzle.solution), 1);
          for (var i = 0; i < 81; i++) {
            if (puzzle.clues[i] != 0) {
              expect(puzzle.clues[i], puzzle.solution[i]);
            }
          }
        }
      }
    });

    test('puzzles vary', () {
      final a = SudokuGenerator.generate(clues: 40, seed: 1);
      final b = SudokuGenerator.generate(clues: 40, seed: 2);
      expect(a.solution, isNot(b.solution));
    });

    test('ambiguous and broken grids are noticed', () {
      expect(SudokuGenerator.countSolutions(List.filled(81, 0)), 2);
      expect(
          SudokuGenerator.countSolutions([5, 5, ...List.filled(79, 0)]), 0);
    });
  });

  group('Tower Builder', () {
    test('a perfect drop keeps the width', () {
      final game = TowerGame()..movingLeft = .255;
      expect(game.drop(), DropResult.perfect);
      expect(game.top.width, .5);
      expect(game.score, 2);
    });

    test('an uneven drop is cut to the part that is supported', () {
      final game = TowerGame()..movingLeft = .35;
      expect(game.drop(), DropResult.trimmed);
      expect(game.top.left, closeTo(.35, 1e-9));
      expect(game.top.width, closeTo(.4, 1e-9));
      expect(game.offcut!.width, closeTo(.1, 1e-9));
    });

    test('missing the tower ends the game', () {
      final game = TowerGame()..movingLeft = .2;
      expect(game.drop(), DropResult.trimmed);
      game.movingLeft = 0;
      expect(game.drop(), DropResult.trimmed);
      final narrow = TowerGame()..blocks.add(const TowerBlock(.8, .1));
      narrow.movingLeft = 0;
      expect(narrow.drop(), DropResult.missed);
      expect(narrow.isOver, isTrue);
    });

    test('three perfect drops in a row widen a cut tower', () {
      final game = TowerGame()..movingLeft = .35;
      game.drop();
      final cut = game.top.width;
      for (var i = 0; i < 3; i++) {
        game
          ..movingLeft = game.top.left
          ..drop();
      }
      expect(game.top.width, greaterThan(cut));
    });

    test('the moving floor stays inside', () {
      final game = TowerGame();
      for (var i = 0; i < 500; i++) {
        game.advance(.05);
        expect(game.movingLeft, inInclusiveRange(0, 1 - game.top.width));
      }
    });
  });

  group('Sketch It', () {
    SketchGame newGame(List<String> names, {int rounds = 1}) => SketchGame(
        names: names, totalRounds: rounds, words: ['Ice cream', 'Cat']);

    test('equal names are told apart', () {
      expect(SketchGame.uniqueNames(['Ali', 'Ali', 'ali', 'Sara']),
          ['Ali', 'Ali 2', 'ali 3', 'Sara']);
    });

    test('a right guess ignores case and spaces', () {
      final game = newGame(['A', 'B', 'C'])..word = 'Ice cream';
      expect(game.guess(0, 'ice cream'), isFalse, reason: 'the drawer');
      expect(game.guess(2, ' ICECREAM '), isTrue);
      expect(game.players.map((p) => p.score), [5, 0, 10]);
      expect(game.ranking.first.name, 'C');
    });

    test('everyone draws once per round', () {
      final game = newGame(['A', 'B', 'C'], rounds: 2);
      final drawers = [game.drawer.name];
      while (game.nextTurn()) {
        drawers.add(game.drawer.name);
      }
      expect(drawers, ['A', 'B', 'C', 'A', 'B', 'C']);
    });
  });
}
