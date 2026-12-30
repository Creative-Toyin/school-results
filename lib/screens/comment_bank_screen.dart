import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/sign_out_button.dart';

const Map<String, String> _levelNames = {
  'primary': 'Primary School Education',
  'jss': 'Junior Secondary (JSS)',
  'sss': 'Senior Secondary (SSS)',
};

const Map<String, String> _reportNames = {
  'half_term': 'Half term',
  'full_term': 'Full term',
};

const List<String> _commentHeaders = [
  'Level',
  'Report',
  'Grade band',
  'Comment',
];

const String _uploadWarning =
    'Before you upload, please read this.\n\n'
    'These comments are used on report cards. Teachers choose their remarks from this list.\n\n'
    'Uploading replaces the saved comments for this report in this sheet. '
    'Saved comments for this report that are not in the sheet will be removed.\n\n'
    'Check the sheet before you upload.';

class CommentBankScreen extends StatefulWidget {
  const CommentBankScreen({super.key, required this.report});

  // Either 'half_term' or 'full_term'.
  final String report;

  @override
  State<CommentBankScreen> createState() => _CommentBankScreenState();
}

class _CommentBankScreenState extends State<CommentBankScreen> {
  String? _schoolId;
  List<Map<String, dynamic>> _bands = [];
  List<Map<String, dynamic>> _comments = [];
  String _level = 'primary';
  bool _busy = false;
  String? _error;
  String? _notice;

  String get _reportName => _reportNames[widget.report] ?? widget.report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<String> _codesFor(String level) => [
    for (final b in _bands)
      if (b['level'] == level) b['code'] as String,
  ];

  List<String> _textsFor(String level, String code) => [
    for (final c in _comments)
      if (c['level'] == level &&
          c['report'] == widget.report &&
          c['grade_code'] == code)
        c['comment'] as String,
  ];

  Future<void> _load() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final membership = await client
          .from('school_members')
          .select('school_id')
          .eq('user_id', userId)
          .limit(1)
          .single();
      final schoolId = membership['school_id'] as String;
      final bands = List<Map<String, dynamic>>.from(
        await client
            .from('grade_bands')
            .select('level, code, min_score')
            .eq('school_id', schoolId)
            .order('min_score', ascending: false),
      );
      final comments = List<Map<String, dynamic>>.from(
        await client
            .from('comment_bank')
            .select('level, report, grade_code, comment')
            .eq('school_id', schoolId)
            .order('comment'),
      );
      if (!mounted) return;
      setState(() {
        _schoolId = schoolId;
        _bands = bands;
        _comments = comments;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load the comments: $e');
    }
  }

  String _cell(List<Data?> row, int index) {
    if (index >= row.length) return '';
    final value = row[index]?.value;
    return value == null ? '' : value.toString().trim();
  }

  // Turns "Half term" or "half_term" into "half_term".
  String _normalReport(String text) =>
      text.trim().toLowerCase().replaceAll(' ', '_');

  Future<void> _download() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final howToFill = [
        'Each row is one comment for one grade band.',
        'Level: type primary, jss or sss.',
        'Report: must say $_reportName on every row.',
        'Grade band: must be a grade band the school has set up for that level, for example A1.',
        'Comment: 2 to 200 characters. Leave the comment empty to skip that row.',
        'Do not change the header row, and do not add or delete columns.',
        'Uploading replaces the saved comments for this report in the sheet.',
      ];
      final excel = Excel.createExcel();
      final sheet = excel['Comments'];
      sheet.appendRow([for (final h in _commentHeaders) TextCellValue(h)]);
      for (final level in _levelNames.keys) {
        for (final band in _bands.where((b) => b['level'] == level)) {
          final code = band['code'] as String;
          final texts = _textsFor(level, code);
          final lines = texts.isEmpty ? [''] : texts;
          for (final text in lines) {
            sheet.appendRow([
              TextCellValue(level),
              TextCellValue(_reportName),
              TextCellValue(code),
              TextCellValue(text),
            ]);
          }
        }
      }
      final help = excel['How to fill'];
      for (final line in howToFill) {
        help.appendRow([TextCellValue(line)]);
      }
      excel.delete('Sheet1');
      final bytes = excel.save();
      if (bytes == null) throw 'Could not build the file.';
      await FileSaver.instance.saveFile(
        name: 'comments_${widget.report}',
        bytes: Uint8List.fromList(bytes),
        fileExtension: 'xlsx',
        mimeType: MimeType.other,
      );
      if (mounted) {
        setState(
          () => _notice = 'Template downloaded. Fill it in, then upload it.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not download the template: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmUpload(int count) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Upload comments?'),
        content: SingleChildScrollView(
          child: Text(
            '$_uploadWarning\n\nThis sheet has $count comments for the $_reportName report.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Upload'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _upload() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (file == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final bytes = await file.readAsBytes();
      final excel = Excel.decodeBytes(bytes);
      final sheet = excel.tables['Comments'];
      if (sheet == null) {
        throw 'The file has no "Comments" sheet. Use the template.';
      }
      final rows = sheet.rows;
      if (rows.isEmpty) throw 'The Comments sheet is empty.';
      final header = rows.first;
      for (var i = 0; i < _commentHeaders.length; i++) {
        if (_cell(header, i).toLowerCase() !=
            _commentHeaders[i].toLowerCase()) {
          throw 'Column ${i + 1} must be "${_commentHeaders[i]}". Use the template.';
        }
      }
      final payload = <Map<String, dynamic>>[];
      var rowNumber = 1;
      for (final row in rows.skip(1)) {
        rowNumber++;
        final comment = _cell(row, 3);
        if (comment.isEmpty) continue;
        final report = _normalReport(_cell(row, 1));
        if (report != widget.report) {
          throw 'Row $rowNumber is for a different report. This page is only for the $_reportName report. Nothing was saved.';
        }
        payload.add({
          'level': _cell(row, 0),
          'report': widget.report,
          'grade_code': _cell(row, 2),
          'comment': comment,
        });
      }
      if (payload.isEmpty) {
        throw 'No comments found in the sheet. Nothing was saved.';
      }
      if (!mounted) return;
      final confirmed = await _confirmUpload(payload.length);
      if (!confirmed) return;
      final saved = await Supabase.instance.client.rpc(
        'apply_comment_list',
        params: {'p_school_id': _schoolId, 'p_rows': payload},
      ) as int;
      if (mounted) setState(() => _notice = '$saved comments saved.');
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Upload failed. Nothing was saved. $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final codes = _codesFor(_level);
    return Scaffold(
      appBar: AppBar(
        title: Text('$_reportName report comments'),
        actions: [signOutButton(context)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Comments for the $_reportName report are kept in one Excel sheet. '
                'Download the template, fill it in, then upload it.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _download,
                child: const Text('Download comment template'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : _upload,
                child: const Text('Upload comment sheet'),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_notice != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _notice!,
                    style: const TextStyle(color: Colors.green),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 24),
              DropdownButtonFormField<String>(
                initialValue: _level,
                decoration: const InputDecoration(labelText: 'Level'),
                items: [
                  for (final e in _levelNames.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _level = v);
                },
              ),
              const SizedBox(height: 16),
              if (codes.isEmpty)
                const Text(
                  'No grade bands for this level yet. Set them up first.',
                ),
              for (final code in codes) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: Text(
                    'Grade $code',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (_textsFor(_level, code).isEmpty)
                  const Text('No comments yet.'),
                for (final text in _textsFor(_level, code))
                  Card(child: ListTile(title: Text(text))),
              ],
              const SizedBox(height: 24),
              const Text(
                'To change comments, edit the sheet and upload it again.',
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
