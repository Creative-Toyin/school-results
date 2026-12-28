import 'package:supabase_flutter/supabase_flutter.dart';

double _toDouble(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}

class TeacherReportRow {
  final String studentId;
  final String studentName;
  final double ca1;
  final double ca2;
  final double otherCa;
  final double exam;
  final double halfTotal;
  final double printedHalf;
  final double fullTotal;
  final int openFlags;
  final String reportStage;
  final bool principalApproved;

  const TeacherReportRow({
    required this.studentId,
    required this.studentName,
    required this.ca1,
    required this.ca2,
    required this.otherCa,
    required this.exam,
    required this.halfTotal,
    required this.printedHalf,
    required this.fullTotal,
    required this.openFlags,
    required this.reportStage,
    required this.principalApproved,
  });

  factory TeacherReportRow.fromMap(Map<String, dynamic> map) {
    return TeacherReportRow(
      studentId: map['student_id'] as String,
      studentName: (map['student_name'] ?? '') as String,
      ca1: _toDouble(map['ca1']),
      ca2: _toDouble(map['ca2']),
      otherCa: _toDouble(map['other_ca']),
      exam: _toDouble(map['exam']),
      halfTotal: _toDouble(map['half_total']),
      printedHalf: _toDouble(map['printed_half']),
      fullTotal: _toDouble(map['full_total']),
      openFlags: (map['open_flags'] ?? 0) as int,
      reportStage: (map['report_stage'] ?? 'submitted') as String,
      principalApproved: (map['principal_approved'] ?? false) as bool,
    );
  }
}

class TeacherReportService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<TeacherReportRow>> reportView({
    required String classId,
    required String subjectId,
    required String term,
    required String report,
  }) async {
    final data = await _client.rpc('teacher_report_view', params: {
      'p_class_id': classId,
      'p_subject_id': subjectId,
      'p_term': term,
      'p_report': report,
    }) as List<dynamic>;

    return data
        .map((row) => TeacherReportRow.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> submitReport({
    required String classId,
    required String subjectId,
    required String term,
    required String report,
  }) async {
    await _client.rpc('submit_teacher_report', params: {
      'p_class_id': classId,
      'p_subject_id': subjectId,
      'p_term': term,
      'p_report': report,
    });
  }
}