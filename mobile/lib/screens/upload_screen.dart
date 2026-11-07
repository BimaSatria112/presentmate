
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_exception.dart';
import '../providers/documents_provider.dart';
import '../services/document_api.dart';
import '../widgets/error_banner.dart';
import 'preview_screen.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  static const _maxBytes = 10 * 1024 * 1024;

  PlatformFile? _file;
  int _fileSize = 0;
  double? _progress;
  String? _error;

  bool get _uploading => _progress != null;

  String _size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(0)} KB';

  Future<void> _pick() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pptx', 'docx'],
    );
    if (file == null) return;

    final ext = file.name.split('.').last.toLowerCase();
    final size = await file.length() ?? 0;

    String? error;
    if (ext != 'pptx' && ext != 'docx') {
      error = 'Format file tidak didukung. Gunakan file .pptx atau .docx.';
    } else if (size > _maxBytes) {
      error = 'Ukuran file ${_size(size)} melebihi batas 10 MB.';
    } else if (file.path == null) {
      error = 'File tidak dapat diakses. Silakan pilih file lain.';
    }

    if (!mounted) return;
    setState(() {
      _error = error;
      _file = error == null ? file : null;
      _fileSize = error == null ? size : 0;
    });
  }

  Future<void> _upload() async {
    final file = _file;
    if (file == null) return;

    final api = context.read<DocumentApi>();
    setState(() {
      _progress = 0;
      _error = null;
    });

    try {
      final result = await api.upload(
        file.path!,
        file.name,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;

      context.read<DocumentsProvider>().refresh();

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PreviewScreen(document: result.document, sections: result.sections),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.fullMessage;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _progress;

    return Scaffold(
      appBar: AppBar(title: const Text('Naskah baru')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Pilih dokumen', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Format yang didukung: PPTX dan DOCX, maksimal 10 MB. '
            'Teks di dalam gambar atau hasil scan belum dapat dibaca.',
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    _file == null ? Icons.upload_file_outlined : Icons.description_outlined,
                    size: 44,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _file?.name ?? 'Belum ada file dipilih',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall,
                  ),
                  if (_file != null) ...[
                    const SizedBox(height: 4),
                    Text(_size(_fileSize), style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _uploading ? null : _pick,
            icon: const Icon(Icons.folder_open),
            label: Text(_file == null ? 'Pilih file' : 'Ganti file'),
          ),
          const SizedBox(height: 12),
          if (progress != null) ...[
            LinearProgressIndicator(value: progress >= 1 ? null : progress),
            const SizedBox(height: 8),
            Text(
              progress >= 1 ? 'Membaca isi dokumen...' : 'Mengunggah ${(progress * 100).round()}%',
              textAlign: TextAlign.center,
            ),
          ] else
            FilledButton(
              onPressed: _file == null ? null : _upload,
              child: const Text('Unggah dan baca dokumen'),
            ),
        ],
      ),
    );
  }
}
