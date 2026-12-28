import 'package:supabase_flutter/supabase_flutter.dart';

class PrincipalReportRow {
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String term;
  final String report;
  final String stage;
  final String? smeVetterId;
  final String? vetterName;
  final DateTime? submittedAt;
  final bool principalApproved;
  final int openFlags;

  const PrincipalReportRow({
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.term,
    required this.report,
    required this.stage,
    required this.smeVetterId,
    required this.vetterName,
    required this.submittedAt,
    required this.principalApproved,
    required this.openFlags,
  });

  factory PrincipalReportRow.fromMap(Map<String, dynamic> map) {
    final submitted = map['submitted_at'];
    return PrincipalReportRow(
      classId: map['class_id'] as String,
      className: (map['class_name'] ?? '') as String,
      subjectId: map['subject_id'] as String,
      subjectName: (map['subject_name'] ?? '') as String,
      term: map['term'] as String,
      report: map['report'] as String,
      stage: (map['stage'] ?? 'submitted') as String,
      smeVetterId: map['sme_vetter_id'] as String?,
      vetterName: map['vetter_name'] as String?,
      submittedAt: submitted == null
          ? null
          : DateTime.parse(submitted as String),
      principalApproved: (map['principal_approved'] ?? false) as bool,
      openFlags: (map['open_flags'] ?? 0) as int,
    );
  }
}

class PrincipalTeacher {
  final String userId;
  final String fullName;
  final String role;

  const PrincipalTeacher({
    required this.userId,
    required this.fullName,
    required this.role,
  });

  factory PrincipalTeacher.fromMap(Map<String, dynamic> map) {
    return PrincipalTeacher(
      userId: map['user_id'] as String,
      fullName: (map['full_name'] ?? '') as String,
      role: (map['role'] ?? '') as String,
    );
  }
}

class PrincipalReviewService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<PrincipalReportRow>> reviewList() async {
    final data = await _client.rpc('principal_review_list') as List<dynamic>;
    return data
        .map((row) => PrincipalReportRow.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<PrincipalTeacher>> teacherList() async {
    final data = await _client.rpc('principal_teacher_list') as List<dynamic>;
    return data
        .map((row) => PrincipalTeacher.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> assignVetter({
    required String classId,
    required String subjectId,
    required String term,
    required String report,
    required String vetterId,
  }) async {
    await _client.rpc(
      'principal_assign_vetter',
      params: {
        'p_class_id': classId,
        'p_subject_id': subjectId,
        'p_term': term,
        'p_report': report,
        'p_vetter_id': vetterId,
      },
    );
  }

  Future<void> decide({
    required String classId,
    required String subjectId,
    required String term,
    required String report,
    required String decision,
  }) async {
    await _client.rpc(
      'principal_decide',
      params: {
        'p_class_id': classId,
        'p_subject_id': subjectId,
        'p_term': term,
        'p_report': report,
        'p_decision': decision,
      },
    );
  }

  Future<void> publish({
    required String classId,
    required String subjectId,
    required String term,
    required String report,
  }) async {
    await _client.rpc(
      'admin_publish_report',
      params: {
        'p_class_id': classId,
        'p_subject_id': subjectId,
        'p_term': term,
        'p_report': report,
      },
    );
  }
}
