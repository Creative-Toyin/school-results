import 'package:flutter_test/flutter_test.dart';
import 'package:school_results/scoring/term_result.dart';

void main() {
  test('sample sheet: totals 451 out of 600 gives 75.2%', () {
    final p = termPercentage([89, 79, 74, 81, 67, 61]);
    expect(p, closeTo(75.17, 0.01));
  });

  test('session average uses only the terms the child has', () {
    expect(sessionPercentage([75.0, 65.0, 85.0]), 75.0);
    expect(sessionPercentage([60.0, 70.0]), 65.0);
  });

  test('promotion compares against the school threshold', () {
    expect(isPromoted(65.0, 50.0), isTrue);
    expect(isPromoted(45.0, 50.0), isFalse);
  });
}