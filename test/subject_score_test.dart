import 'package:flutter_test/flutter_test.dart';
import 'package:school_results/scoring/subject_score.dart';

void main() {
  test('worked example: CA 5,4,5,5 and exam 70 gives 89', () {
    final score = SubjectScore(cas: [5, 4, 5, 5], exam: 70);
    expect(score.caTotal, 19);
    expect(score.total, 89);
  });

  test('rejects a CA above 5', () {
    expect(
      () => SubjectScore(cas: [6, 0, 0, 0], exam: 0),
      throwsArgumentError,
    );
  });
}