import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';

import 'corner_console_service.dart';

const _navy = Color(0xFF0B2A4F);

class CornerConsoleScreen extends StatefulWidget {
  const CornerConsoleScreen({super.key});

  @override
  State<CornerConsoleScreen> createState() => _CornerConsoleScreenState();
}

class _CornerConsoleScreenState extends State<CornerConsoleScreen> {
  final _svc = CornerConsoleService();
  int _tab = 0;
  bool _loading = true;
  bool? _allowed;
  String? _error;
  Map<String, dynamic> _counts = {};
  List<Map<String, dynamic>> _schools = [];
  List<Map<String, dynamic>> _receipts = [];
  List<Map<String, dynamic>> _verifications = [];
  List<Map<String, dynamic>> _resets = [];
  String _schoolFilter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final allowed = await _svc.isCornerAdmin();
      if (!allowed) {
        setState(() {
          _allowed = false;
          _loading = false;
        });
        return;
      }
      final results = await Future.wait([
        _svc.counts(),
        _svc.schools(),
        _svc.receipts(),
        _svc.verificationRequests(),
        _svc.resetRequests(),
      ]);
      setState(() {
        _allowed = true;
        _counts = results[0] as Map<String, dynamic>;
        _schools = results[1] as List<Map<String, dynamic>>;
        _receipts = results[2] as List<Map<String, dynamic>>;
        _verifications = results[3] as List<Map<String, dynamic>>;
        _resets = results[4] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _downloadReceipts() async {
    final rows = <List<Object?>>[
      ['Date', 'School ID', 'Type', 'Message'],
      for (final r in _receipts)
        [r['created_at'], r['school_id'], r['type'], r['message']],
    ];
    await FileSaver.instance.saveFile(
      name:
          'corner_receipts_${DateTime.now().toIso8601String().substring(0, 10)}',
      bytes: _svc.toCsv(rows),
      fileExtension: 'csv',
      mimeType: MimeType.csv,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Corner Admin'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _body(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            label: 'Schools',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Receipts',
          ),
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            label: 'Queues',
          ),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)),
      );
    }
    if (_allowed == false) {
      return const Center(child: Text('This account is not a Corner Admin.'));
    }
    switch (_tab) {
      case 0:
        return _overview();
      case 1:
        return _schoolsTab();
      case 2:
        return _receiptsTab();
      case 3:
        return _queuesTab();
      default:
        return const Center(
          child: Text(
            'Platform health, terms tracker and activity log come in a later step.',
          ),
        );
    }
  }

  Widget _overview() {
    int n(String k) => (_counts[k] as num?)?.toInt() ?? 0;
    final tiles = [
      ('Registered', n('registered')),
      ('Active', n('active')),
      ('Inactive', n('inactive')),
      ('Setup done', n('setup_done')),
      ('Setup pending', n('setup_pending')),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final t in tiles)
          Card(
            child: ListTile(
              title: Text(t.$1),
              trailing: Text(
                '${t.$2}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _schoolsTab() {
    final shown = _schools
        .where(
          (s) => _schoolFilter == 'all' || s['account_status'] == _schoolFilter,
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            children: [
              for (final f in ['all', 'active', 'inactive'])
                ChoiceChip(
                  label: Text(f[0].toUpperCase() + f.substring(1)),
                  selected: _schoolFilter == f,
                  onSelected: (_) => setState(() => _schoolFilter = f),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              for (final s in shown)
                ListTile(
                  title: Text('${s['code'] ?? ''}'),
                  subtitle: Text(
                    'Setup: ${s['setup_stage']} · Last active: ${s['last_active_at'] ?? 'never'}',
                  ),
                  trailing: Text('${s['account_status'] ?? ''}'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _receiptsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: Text('${_receipts.length} receipts')),
              FilledButton.icon(
                onPressed: _downloadReceipts,
                icon: const Icon(Icons.download),
                label: const Text('Download'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              for (final r in _receipts)
                ListTile(
                  title: Text('${r['message'] ?? r['type'] ?? ''}'),
                  subtitle: Text(
                    '${r['type'] ?? ''} · ${r['created_at'] ?? ''}',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _queuesTab() {
    final pendingVerif = _verifications
        .where((v) => v['status'] == 'pending')
        .toList();
    final resetsToDo = _resets
        .where(
          (r) =>
              r['status'] == 'pending_verification' ||
              r['status'] == 'verified',
        )
        .toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'Verification requests',
          style: TextStyle(fontWeight: FontWeight.w700, color: _navy),
        ),
        if (pendingVerif.isEmpty) const Text('None waiting.'),
        for (final v in pendingVerif)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('School ${v['school_id']} · ${v['method']}'),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => _run(
                          () => _svc.decideVerification(
                            v['id'] as String,
                            'rejected',
                          ),
                        ),
                        child: const Text('Reject'),
                      ),
                      FilledButton(
                        onPressed: () => _run(
                          () => _svc.decideVerification(
                            v['id'] as String,
                            'approved',
                          ),
                        ),
                        child: const Text('Approve'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'Password reset requests',
          style: TextStyle(fontWeight: FontWeight.w700, color: _navy),
        ),
        if (resetsToDo.isEmpty) const Text('None waiting.'),
        for (final r in resetsToDo)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('School ${r['school_id']} · ${r['status']}'),
                  Row(
                    children: [
                      if (r['status'] == 'pending_verification')
                        FilledButton(
                          onPressed: () =>
                              _run(() => _svc.verifyReset(r['id'] as String)),
                          child: const Text('Verify'),
                        ),
                      if (r['status'] == 'verified')
                        FilledButton(
                          onPressed: () =>
                              _run(() => _svc.sendResetLink(r['id'] as String)),
                          child: const Text('Send link'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
