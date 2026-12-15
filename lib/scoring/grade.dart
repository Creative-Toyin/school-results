class Grade {
  final String code; // for example A1
  final String remark; // for example Excellent
  final int min; // lowest score in this band

  const Grade(this.code, this.remark, this.min);
}

// Smith Care College bands, highest first
const smithCareGrades = [
  Grade('A1', 'Excellent', 75),
  Grade('B2', 'Very good', 70),
  Grade('B3', 'Good', 65),
  Grade('C4', 'Credit', 60),
  Grade('C5', 'Credit', 55),
  Grade('C6', 'Credit', 50),
  Grade('D7', 'Pass', 45),
  Grade('E8', 'Fair', 40),
  Grade('F9', 'Fail', 0),
];

Grade gradeFor(int total, List<Grade> bands) {
  for (final grade in bands) {
    if (total >= grade.min) return grade;
  }
  return bands.last;
}