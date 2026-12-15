// Term percentage: subject totals (each out of 100) as a percentage
double termPercentage(List<int> subjectTotals) {
  if (subjectTotals.isEmpty) {
    throw ArgumentError('No subjects');
  }
  final sum = subjectTotals.fold(0, (a, b) => a + b);
  return sum * 100 / (subjectTotals.length * 100);
}

// Session percentage: average of the terms the child has
double sessionPercentage(List<double> termPercentages) {
  if (termPercentages.isEmpty) {
    throw ArgumentError('No terms');
  }
  return termPercentages.reduce((a, b) => a + b) / termPercentages.length;
}

// Promotion is decided against the school's own threshold
bool isPromoted(double sessionPercentage, double threshold) {
  return sessionPercentage >= threshold;
}