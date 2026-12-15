class SubjectScore {
  final List<int> cas; // four CA scores, each 0 to 5
  final int exam; // exam score, 0 to 80

  SubjectScore({required this.cas, required this.exam}) {
    if (cas.length != 4) {
      throw ArgumentError('Expected 4 CA scores');
    }
    for (final ca in cas) {
      if (ca < 0 || ca > 5) {
        throw ArgumentError('Each CA must be 0 to 5');
      }
    }
    if (exam < 0 || exam > 80) {
      throw ArgumentError('Exam must be 0 to 80');
    }
  }

  int get caTotal => cas.fold(0, (sum, ca) => sum + ca);

  int get total => caTotal + exam;
}