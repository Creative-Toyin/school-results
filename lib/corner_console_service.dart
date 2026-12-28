// ===== FILE 1: lib/services/corner_console_service.dart =====
import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class CornerConsoleService {
  final SupabaseClient _db = Supabase.instance.client;

  Future<bool> isCornerAdmin() async {
    final res = await _db.rpc('is_corner_admin');
    return res == true;
  }

  Future<Map<String, dynamic>> counts() async {
    final res = await _db.rpc('corner_counts');
    return Map<String, dynamic>.from(res as Map);
  }

  Future<List<Map<String, dynamic>>> schools() async {
    final rows = await _db.from('corner_school_status').select();
    final stages = await _db.rpc('corner_school_setup_stages') as List;
    final stageBySchool = <String, String>{
      for (final s in stages)
        (s as Map)['school_id'] as String: s['setup_stage'] as String,
    };
    return (rows as List).map((r) {
      final m = Map<String, dynamic>.from(r as Map);
      final id = (m['school_id'] ?? m['id']) as String?;
      m['setup_stage'] = stageBySchool[id] ?? '';
      return m;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> receipts() async {
    final rows = await _db
        .from('corner_receipts')
        .select()
        .order('created_at', ascending: false)
        .limit(500);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<List<Map<String, dynamic>>> verificationRequests() async {
    final rows = await _db
        .from('verification_requests')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<List<Map<String, dynamic>>> resetRequests() async {
    final rows = await _db
        .from('password_reset_requests')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> decideVerification(String id, String decision) async {
    await _db.rpc('corner_decide_verification',
        params: {'p_id': id, 'p_decision': decision});
  }

  Future<void> verifyReset(String id) async {
    await _db.rpc('corner_verify_reset', params: {'p_id': id});
  }

  Future<void> sendResetLink(String id) async {
    final res = await _db.functions
        .invoke('send-reset-link', body: {'request_id': id});
    if (res.status != 200) {
      throw Exception('Could not send the link (status ${res.status})');
    }
  }

  Uint8List toCsv(List<List<Object?>> rows) {
    String esc(Object? v) {
      final s = v?.toString() ?? '';
      final needsQuotes =
          s.contains(',') || s.contains('"') || s.contains('\n');
      return needsQuotes ? '"${s.replaceAll('"', '""')}"' : s;
    }

    final text = rows.map((r) => r.map(esc).join(',')).join('\r\n');
    return Uint8List.fromList(utf8.encode(text));
  }
}