import 'dart:convert';
import 'dart:io' as io;

import 'package:chess_dna/core/chess/chess_utils.dart';
import 'package:chess_dna/core/chess/opening_classifier.dart';
import 'package:chess_dna/features/learn/data/curriculum_data.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'every starter Lichess puzzle is 100% legal and mateIn1 ends in checkmate',
    () {
      final file = io.File('assets/puzzles/starter_puzzles.json');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'starter_puzzles.json must exist',
      );
      final list = jsonDecode(file.readAsStringSync()) as List<dynamic>;
      expect(list.length, greaterThanOrEqualTo(3500));

      var invalid = 0;
      final errors = <String>[];
      for (final raw in list) {
        final p = raw as Map<String, dynamic>;
        final id = p['id'] as String;
        final fen = p['fen'] as String;
        final moves = (p['moves'] as List).cast<String>();
        final themes = (p['themes'] as List).cast<String>();

        Position? pos = tryParseFen(fen);
        if (pos == null) {
          invalid += 1;
          errors.add('$id: bad FEN $fen');
          continue;
        }
        for (final uci in moves) {
          final m = Move.parse(uci);
          if (m == null || !pos!.isLegal(m)) {
            invalid += 1;
            errors.add('$id: illegal move $uci in ${pos?.fen}');
            pos = null;
            break;
          }
          pos = pos.play(m);
        }
        if (pos != null && themes.contains('mateIn1') && !pos.isCheckmate) {
          invalid += 1;
          errors.add('$id: tagged mateIn1 but final pos is not checkmate');
        }
      }
      expect(invalid, 0, reason: errors.take(15).join('\n'));
    },
  );

  test('every CC0 ECO opening TSV loads and classifies iconic lines', () {
    final buf = StringBuffer();
    for (final vol in ['a', 'b', 'c', 'd', 'e']) {
      buf.writeln(io.File('assets/openings/$vol.tsv').readAsStringSync());
    }
    final classifier = OpeningClassifier.fromTsvString(buf.toString());
    expect(classifier.entryCount, greaterThan(3000));

    final italian = classifier.classifySans(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4']);
    expect(italian.eco, 'C50');
    expect(italian.name, contains('Italian'));

    final sicilian = classifier.classifySans([
      'e4',
      'c5',
      'Nf3',
      'd6',
      'd4',
      'cxd4',
      'Nxd4',
      'Nf6',
      'Nc3',
      'a6',
    ]);
    expect(sicilian.eco, 'B90');
    expect(sicilian.name, contains('Najdorf'));
  });

  test('every authored curriculum lesson step FEN and expected move is legal', () {
    final errors = <String>[];
    for (final lesson in ChessCurriculum.lessons) {
      expect(lesson.steps, isNotEmpty, reason: '${lesson.id} has no steps');
      expect(lesson.quiz, isNotEmpty, reason: '${lesson.id} has no quiz');
      for (final step in lesson.steps) {
        Position? pos = tryParseFen(step.fen);
        if (pos == null) {
          errors.add('${lesson.id}/${step.title}: invalid FEN ${step.fen}');
          continue;
        }
        for (var i = 0; i < step.expectedMovesUci.length; i++) {
          final uci = step.expectedMovesUci[i];
          final m = Move.parse(uci);
          if (m == null || !pos!.isLegal(m)) {
            errors.add(
              '${lesson.id}/${step.title}: illegal expected move $uci on ${pos?.fen}',
            );
            break;
          }
          pos = pos.play(m);
          if (i < step.opponentRepliesUci.length) {
            final reply = Move.parse(step.opponentRepliesUci[i]);
            if (reply == null || !pos.isLegal(reply)) {
              errors.add(
                '${lesson.id}/${step.title}: illegal reply ${step.opponentRepliesUci[i]}',
              );
              break;
            }
            pos = pos.play(reply);
          }
        }
      }
      for (final q in lesson.quiz) {
        expect(q.correctIndex, inInclusiveRange(0, q.options.length - 1));
      }
    }
    expect(errors, isEmpty, reason: errors.join('\n'));
  });
}
