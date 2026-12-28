import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final _search = TextEditingController();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser!.id;
      final membership = await client
          .from('school_members')
          .select('school_id')
          .eq('user_id', uid)
          .limit(1)
          .maybeSingle();
      if (membership == null) {
        throw Exception('No school found for this user');
      }
      final data = await client
          .from('audit_log')
          .select()
          .eq('school_id', membership['school_id'] as String)
          .order('created_at', ascending: false)
          .limit(500);
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the audit log. Please try again.';
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _rows;
    return _rows.where((row) {
      final text = [
        row['action'],
        row['table_name'],
        row['detail'],
      ].map((v) => '$v').join(' ').toLowerCase();
      return text.contains(q);
    }).toList();
  }

  String _title(String action) {
    final words = action.replaceAll('_', ' ');
    if (words.isEmpty) return action;
    return '${words[0].toUpperCase()}${words.substring(1)}';
  }

  String _details(dynamic raw) {
    if (raw == null) return '';
    try {
      final map = raw is String ? jsonDecode(raw) : raw;
      if (map is Map) {
        return map.entries.map((e) => '${e.key}: ${e.value}').join(' · ');
      }
      return raw.toString();
    } catch (_) {
      return raw.toString();
    }
  }

  String _when(String? iso) {
    if (iso == null) return '';
    final t = DateTime.tryParse(iso)?.toLocal();
    if (t == null) return iso;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.day}/${t.month}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.wash,
      appBar: AppBar(
        title: const Text('Audit log'),
        backgroundColor: Brand.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by action, table or staff ID',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Brand.line),
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(onRefresh: _load, child: _body()),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _message(_error!);
    }
    final rows = _filtered;
    if (rows.isEmpty) {
      return _message(
        _rows.isEmpty ? 'No changes yet.' : 'No matching changes.',
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) => _card(rows[i]),
    );
  }

  Widget _message(String text) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Center(
          child: Text(text, style: const TextStyle(color: Brand.muted)),
        ),
      ],
    );
  }

  Widget _card(Map<String, dynamic> row) {
    final details = _details(row['detail']);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _title('${row['action'] ?? ''}'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Brand.navy,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Table: ${row['table_name'] ?? '-'}',
            style: const TextStyle(color: Brand.muted, fontSize: 12),
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              details,
              style: const TextStyle(color: Brand.navy, fontSize: 12),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            _when(row['created_at'] as String?),
            style: const TextStyle(color: Brand.muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
