
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_exception.dart';
import '../models/document_models.dart';
import '../providers/documents_provider.dart';
import '../services/document_api.dart';
import '../widgets/error_banner.dart';
import '../widgets/notice_banner.dart';
import 'generation_screen.dart';

const _styles = {
  'formal_natural': 'Formal natural',
  'formal': 'Formal baku',
  'santai': 'Santai sopan',
};

const _styleHints = {
  'formal_natural':
      'Seperti mahasiswa yang menjelaskan materi di depan kelas (disarankan).',
  'formal': 'Bahasa baku dan runtut, tetap mudah diucapkan.',
  'santai':
      'Akrab seperti berbicara kepada teman sekelas, tetap sopan.',
};

class PreviewScreen extends StatefulWidget {
  const PreviewScreen({
    super.key,
    required this.document,
    required this.sections,
  });

  final DocumentInfo document;
  final List<SectionItem> sections;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  String _style = 'formal_natural';
  double _minutes = 5;
  bool _consent = false;
  bool _starting = false;
  String? _error;

  Future<void> _start() async {
    final api = context.read<DocumentApi>();
    setState(() {
      _starting = true;
      _error = null;
    });

    try {
      final run = await api.generate(
        widget.document.id,
        _style,
        _minutes.round(),
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GenerationScreen(
            documentId: widget.document.id,
            run: run,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fullMessage);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = widget.document.fileType == 'pptx'
        ? 'slide'
        : 'bagian';
    final usage = context.watch<DocumentsProvider>().usage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil baca dokumen'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.document.originalName,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.sections.length} $unit berhasil dibaca. Ketuk untuk melihat teksnya.',
          ),
          if (widget.document.warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            NoticeBanner(
              widget.document.warnings.join('\n'),
              icon: Icons.warning_amber_rounded,
            ),
          ],
          const SizedBox(height: 12),
          for (final s in widget.sections)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text(
                  s.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${s.charCount} karakter'),
                childrenPadding: const EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  16,
                ),
                expandedCrossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  SelectableText(s.sourceText),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'Pengaturan naskah',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          const Text('Gaya bahasa'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final e in _styles.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _style == e.key,
                  onSelected: _starting
                      ? null
                      : (_) => setState(() => _style = e.key),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _styleHints[_style] ?? '',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Text('Target durasi: ${_minutes.round()} menit'),
          Slider(
            value: _minutes,
            min: 1,
            max: 30,
            divisions: 29,
            label: '${_minutes.round()} menit',
            onChanged: _starting
                ? null
                : (v) => setState(() => _minutes = v),
          ),
          Text(
            'Durasi hanya menjadi acuan bagi AI, bukan jaminan lama bicara yang persis.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          const NoticeBanner(
            'Naskah dibuat dengan Gemini API versi gratis. Pada versi gratis, Google dapat memakai '
            'isi dokumen yang dikirim untuk meningkatkan produknya. Jangan membuat naskah dari '
            'dokumen yang bersifat rahasia.',
            icon: Icons.privacy_tip_outlined,
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: _starting
                ? null
                : (v) => setState(() => _consent = v ?? false),
            title: const Text('Saya mengerti dan setuju'),
          ),
          const SizedBox(height: 8),

          if (usage != null && usage.remaining <= 0) ...[
            const NoticeBanner(
              'Jatah pembuatan naskah hari ini sudah habis, jadi permintaan kemungkinan ditolak. '
              'Jatah diperbarui setiap tengah malam. Jika sudah lewat tengah malam, tombol di bawah tetap bisa dicoba.',
              icon: Icons.hourglass_bottom_rounded,
            ),
            const SizedBox(height: 12),
          ],

          if (_error != null) ...[
            ErrorBanner(_error!),
            const SizedBox(height: 16),
          ],
          FilledButton.icon(
            onPressed: (_consent && !_starting) ? _start : null,
            icon: _starting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.auto_awesome),
            label: const Text('Buat naskah'),
          ),
        ],
      ),
    );
  }
}
