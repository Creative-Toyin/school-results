import 'package:flutter_test/flutter_test.dart';
import 'package:school_results/scoring/grade.dart';

void main() {
  test('89 is A1 Excellent', () {
    final g = gradeFor(89, smithCareGrades);
    expect(g.code, 'A1');
    expect(g.remark, 'Excellent');
  });

  test('boundaries fall in the right band', () {
    expect(gradeFor(75, smithCareGrades).code, 'A1');
    expect(gradeFor(74, smithCareGrades).code, 'B2');
    expect(gradeFor(40, smithCareGrades).code, 'E8');
    expect(gradeFor(39, smithCareGrades).code, 'F9');
    expect(gradeFor(0, smithCareGrades).code, 'F9');
  });
}