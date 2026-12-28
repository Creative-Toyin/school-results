import 'package:supabase_flutter/supabase_flutter.dart';

class VettingRow {
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String term;
  final String report;
  final String stage;
  final String ownerName;
  final int openFlags;

  const VettingRow({
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.term,
    required this.report,
    required this.stage,
    required this.ownerName,
    required this.openFlags,
  });

  factory VettingRow.fromMap(Map<String, dynamic> map) {
    return VettingRow(
      classId: map['class_id'] as String,
      className: (map['class_name'] ?? '') as String,
      subjectId: map['subject_id'] as String,
      subjectName: (map['subject_name'] ?? '') as String,
      term: map['term'] as String,
      report: map['report'] as String,
      stage: (map['stage'] ?? 'sme_vetting') as String,
      ownerName: (map['owner_name'] ?? '') as String,
      openFlags: (map['open_flags'] ?? 0) as int,
    );
  }
}

class VettingService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<List<VettingRow>> vettingList() async {
    final data = await _client.rpc('my_vetting_list') as List<dynamic>;
    return data
        .map((row) => VettingRow.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> decide({
    required String classId,
    required String subjectId,
    required String term,
    required String report,
    required String decision,
  }) async {
    await _client.rpc(
      'sme_vetter_decide',
      params: {
        'p_class_id': classId,
        'p_subject_id': subjectId,
        'p_term': term,
        'p_report': report,
        'p_decision': decision,
      },
    );
  }
}
