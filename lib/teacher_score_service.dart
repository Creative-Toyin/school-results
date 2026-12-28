import 'package:supabase_flutter/supabase_flutter.dart';

class TeacherScoreService {
  final SupabaseClient _db = Supabase.instance.client;

  Future<List<Map<String, dynamic>>> teacherHome() async {
    final rows = await _db.rpc('teacher_home');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<List<Map<String, dynamic>>> scoreSheet({
    required String classId,
    required String subjectId,
    required String term,
  }) async {
    final rows = await _db.rpc(
      'get_score_sheet',
      params: {
        'p_class_id': classId,
        'p_subject_id': subjectId,
        'p_term': term,
      },
    );
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> saveScore({
    required String studentId,
    required String classId,
    required String subjectId,
    required String term,
    required String report,
    required num ca1,
    required num ca2,
    num? ca3,
    num? ca4,
    num? exam,
  }) async {
    await _db.rpc(
      'save_score',
      params: {
        'p_student_id': studentId,
        'p_class_id': classId,
        'p_subject_id': subjectId,
        'p_term': term,
        'p_report': report,
        'p_ca1': ca1,
        'p_ca2': ca2,
        'p_ca3': ca3,
        'p_ca4': ca4,
        'p_exam': exam,
      },
    );
  }
}
