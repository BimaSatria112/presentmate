
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'practice_screen.dart';
import 'reader_screen.dart';
import '../core/api_exception.dart';
import '../models/document_models.dart';
import '../services/document_api.dart';
import '../widgets/error_banner.dart';
import '../widgets/notice_banner.dart';
import 'edit_script_screen.dart';
import 'preview_screen.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.documentId});

  final int documentId;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  List<ScriptItem>? _items;
  String? _error;
  bool _loading = true;
  int _targetMinutes = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<DocumentApi>();

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await api.getScripts(widget.documentId);
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _targetMinutes = result.targetMinutes;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fullMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _edit(int index) async {
    final items = _items;
    if (items == null) return;

    final updated = await Navigator.of(context).push<ScriptItem>(
      MaterialPageRoute<ScriptItem>(
        builder: (_) => EditScriptScreen(item: items[index]),
      ),
    );

    if (updated != null && mounted) {
      setState(() => items[index] = updated);
    }
  }

  void _openReader(int index) {
    final items = _items;
    if (items == null || items.isEmpty) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(
          items: items,
          initialIndex: index,
        ),
      ),
    );
  }

  void _openPractice() {
    final items = _items;
    if (items == null || items.isEmpty) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          items: items,
          targetMinutes: _targetMinutes,
        ),
      ),
    );
  }

  Future<void> _regenerate() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat ulang naskah?'),
        content: const Text(
          'Naskah baru akan menggantikan yang tampil sekarang, termasuk hasil editan Anda, '
          'dan memakai jatah pembuatan naskah harian.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final api = context.read<DocumentApi>();

    try {
      final result = await api.getSections(widget.documentId);
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PreviewScreen(
            document: result.document,
            sections: result.sections,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.fullMessage)),
      );
    }
  }

  Widget _stat(
    ThemeData theme,
    IconData icon,
    String value,
    String label,
  ) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(
    ThemeData theme,
    String text, {
    bool highlight = false,
  }) {
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: highlight
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: highlight
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _scriptCard(
    ThemeData theme,
    List<ScriptItem> items,
    int i,
  ) {
    final item = items[i];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.notes_rounded,
                        size: 20,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                children: [
                  _pill(theme, '${item.wordCount} kata'),
                  if (item.isEdited)
                    _pill(theme, 'Diedit', highlight: true),
                ],
              ),

              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SelectableText(
                  item.scriptText,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    height: 1.6,
                  ),
                ),
              ),

              const SizedBox(height: 4),

              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _openReader(i),
                      icon: const Icon(
                        Icons.menu_book_rounded,
                        size: 18,
                      ),
                      label: const Text('Baca'),
                    ),
                    TextButton.icon(
                      onPressed: () => _copy(
                        item.scriptText,
                        'Naskah bagian disalin.',
                      ),
                      icon: const Icon(
                        Icons.copy_rounded,
                        size: 18,
                      ),
                      label: const Text('Salin'),
                    ),
                    TextButton.icon(
                      onPressed: () => _edit(i),
                      icon: const Icon(
                        Icons.edit_rounded,
                        size: 18,
                      ),
                      label: const Text('Edit'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _items;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Naskah presentasi'),
        actions: [
          if (items != null && items.isNotEmpty) ...[
            IconButton(
              tooltip: 'Latihan baca',
              icon: const Icon(Icons.mic_none_rounded),
              onPressed: _openPractice,
            ),
            IconButton(
              tooltip: 'Mode baca',
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: () => _openReader(0),
            ),
          ],
          PopupMenuButton<String>(
            tooltip: 'Opsi lain',
            onSelected: (v) {
              if (v == 'copy_all' && items != null) {
                _copy(
                  items.map((e) => '${e.title}\n${e.scriptText}').join('\n\n'),
                  'Seluruh naskah disalin.',
                );
              } else if (v == 'regenerate') {
                _regenerate();
              }
            },
            itemBuilder: (_) => [
              if (items != null && items.isNotEmpty)
                const PopupMenuItem(
                  value: 'copy_all',
                  child: Text('Salin semua naskah'),
                ),
              const PopupMenuItem(
                value: 'regenerate',
                child: Text('Buat ulang naskah'),
              ),
            ],
          ),
        ],
      ),

      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ErrorBanner(_error!),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    Builder(
                      builder: (_) {
                        final words = items!.fold<int>(
                          0,
                          (sum, e) => sum + e.wordCount,
                        );

                        final minutes = (words / 130)
                            .clamp(1, 999)
                            .round();

                        return Row(
                          children: [
                            _stat(
                              theme,
                              Icons.view_agenda_outlined,
                              '${items.length}',
                              'Bagian',
                            ),
                            const SizedBox(width: 10),
                            _stat(
                              theme,
                              Icons.text_fields_rounded,
                              '$words',
                              'Kata',
                            ),
                            const SizedBox(width: 10),
                            _stat(
                              theme,
                              Icons.timer_outlined,
                              '±$minutes',
                              'Menit bicara',
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 14),

                    const NoticeBanner(
                      'Naskah ini adalah draf bantuan AI. Periksa kembali ketepatan isi, istilah, '
                      'dan angka sebelum dipakai untuk presentasi.',
                    ),

                    const SizedBox(height: 16),

                    for (var i = 0; i < items!.length; i++)
                      _scriptCard(theme, items, i),
                  ],
                ),
    );
  }
}
