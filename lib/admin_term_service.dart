import 'package:supabase_flutter/supabase_flutter.dart';

class AdminTermState {
  final String? activeTerm;
  final String? openReport;

  const AdminTermState({required this.activeTerm, required this.openReport});
}

class AdminTermService {
  final SupabaseClient _client = Supabase.instance.client;

  Future<AdminTermState> load() async {
    final userId = _client.auth.currentUser!.id;
    final membership = await _client
        .from('school_members')
        .select('school_id')
        .eq('user_id', userId)
        .limit(1)
        .single();
    final schoolId = membership['school_id'] as String;

    final school = await _client
        .from('schools')
        .select('open_report')
        .eq('id', schoolId)
        .single();
    final terms = await _client
        .from('school_terms')
        .select('term')
        .eq('school_id', schoolId)
        .eq('is_active', true)
        .limit(1);

    return AdminTermState(
      activeTerm: terms.isNotEmpty ? terms.first['term'] as String : null,
      openReport: school['open_report'] as String?,
    );
  }

  Future<void> setActiveTerm(String term) async {
    await _client.rpc('admin_set_active_term', params: {'p_term': term});
  }

  Future<void> setOpenReport(String? report) async {
    await _client.rpc('admin_set_open_report', params: {'p_report': report});
  }
}
