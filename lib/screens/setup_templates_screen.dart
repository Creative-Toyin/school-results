import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';

const List<String> _readFirst = [
  'Fill in the sheets in this order: Classes, Subjects, Staff, Assignments, Students, Grade bands.',
  'Do not change the column headings, and do not change the ID columns at the end of each sheet.',
  'If one teacher has more than one role, add one row for each role, using the same Teacher ID.',
  'Use the Role list on the Staff sheet. SME means Subject Matter Expert: the teacher who checks results before they are published.',
  'Every row is checked when you upload. If one row is wrong, the upload stops and tells you which row.',
  'If your school adds a new role, download the Staff sheet again so the Role list is up to date.',
];

const List<String> _sections = [
  'Classes',
  'Subjects',
  'Staff',
  'Assignments',
  'Students',
  'Grade bands',
];

class SetupTemplatesScreen extends StatefulWidget {
  const SetupTemplatesScreen({super.key});

  @override
  State<SetupTemplatesScreen> createState() => _SetupTemplatesScreenState();
}

class _SetupTemplatesScreenState extends State<SetupTemplatesScreen> {
  bool _agreed = false;
  bool _continued = false;

  void _soon(String name) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$name template: coming in the next build')),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Brand.line),
      ),
      child: child,
    );
  }

  Widget _readScreen() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Read this before you download',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Brand.navy,
                ),
              ),
              const SizedBox(height: 12),
              for (final line in _readFirst)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '• $line',
                    style: const TextStyle(fontSize: 14, color: Brand.navy),
                  ),
                ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
                title: const Text(
                  'I have read this',
                  style: TextStyle(fontWeight: FontWeight.w700, color: Brand.navy),
                ),
              ),
              const SizedBox(height: 8),
              PressScale(
                child: FilledButton(
                  onPressed: _agreed ? () => setState(() => _continued = true) : null,
                  child: const Text('Continue'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _listScreen() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Setup templates',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Brand.navy,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Download one Excel sheet for each section, fill it in, then upload it.',
                style: TextStyle(fontSize: 13, color: Brand.muted),
              ),
              const SizedBox(height: 12),
              for (final name in _sections)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PressScale(
                    child: OutlinedButton.icon(
                      onPressed: () => _soon(name),
                      icon: const Icon(Icons.file_download_rounded),
                      label: Text('$name template'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Setup templates')),
      body: _continued ? _listScreen() : _readScreen(),
    );
  }
}
