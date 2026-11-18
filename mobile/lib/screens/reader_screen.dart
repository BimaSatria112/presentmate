import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/prefs.dart';
import '../core/theme.dart';
import '../models/document_models.dart';

String _formatDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return m == 0 ? '$s dtk' : '$m mnt $s dtk';
}

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.items, this.initialIndex = 0});

  final List<ScriptItem> items;
  final int initialIndex;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  double _fontSize = 24;
  bool _dark = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = context.read<AppPrefs>();
    final size = await prefs.readerFontSize();
    final dark = await prefs.readerDark();
    if (!mounted) return;
    setState(() {
      _fontSize = size;
      _dark = dark;
    });
  }

  void _changeSize(double delta) {
    final next = (_fontSize + delta).clamp(16.0, 44.0).toDouble();
    if (next == _fontSize) return;
    setState(() => _fontSize = next);
    context.read<AppPrefs>().setReaderFontSize(next);
  }

  void _toggleDark() {
    setState(() => _dark = !_dark);
    context.read<AppPrefs>().setReaderDark(_dark);
  }

  void _go(int page) {
    _controller.animateToPage(page, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    final bg = _dark ? const Color(0xFF14101F) : const Color(0xFFFFFBF2);
    final fg = _dark ? const Color(0xFFF3EEFF) : const Color(0xFF1F1235);
    final accent = _dark ? const Color(0xFFC4B5FD) : kBrandPrimary;
    final muted = fg.withValues(alpha: 0.6);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        title: Text('${_index + 1} / $total', style: TextStyle(color: fg)),
        actions: [
          IconButton(
            tooltip: 'Perkecil huruf',
            icon: const Icon(Icons.text_decrease_rounded),
            onPressed: () => _changeSize(-2),
          ),
          IconButton(
            tooltip: 'Perbesar huruf',
            icon: const Icon(Icons.text_increase_rounded),
            onPressed: () => _changeSize(2),
          ),
          IconButton(
            tooltip: _dark ? 'Latar terang' : 'Latar gelap',
            icon: Icon(_dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: _toggleDark,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: total == 0 ? 0 : (_index + 1) / total,
              minHeight: 3,
              backgroundColor: fg.withValues(alpha: 0.08),
              color: accent,
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: total,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final item = widget.items[i];
                  final seconds = (item.wordCount / 130 * 60).round();

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.wordCount} kata · sekitar ${_formatDuration(seconds)}',
                          style: TextStyle(color: muted, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          item.scriptText,
                          style: TextStyle(color: fg, fontSize: _fontSize, height: 1.7),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52), foregroundColor: fg),
                      onPressed: _index > 0 ? () => _go(_index - 1) : null,
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Sebelumnya'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: _index < total - 1 ? () => _go(_index + 1) : null,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Berikutnya'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}