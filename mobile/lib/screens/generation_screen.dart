
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_exception.dart';
import '../models/document_models.dart';
import '../providers/documents_provider.dart';
import '../services/document_api.dart';
import 'result_screen.dart';

class GenerationScreen extends StatefulWidget {
  const GenerationScreen({super.key, required this.documentId, required this.run});

  final int documentId;
  final RunInfo run;

  @override
  State<GenerationScreen> createState() => _GenerationScreenState();
}

class _GenerationScreenState extends State<GenerationScreen> {
  Timer? _timer;
  bool _polling = false;
  int _failures = 0;
  RunInfo? _run;
  String? _connError;

  @override
  void initState() {
    super.initState();
    _run = widget.run;
    _startTimer();
    _poll();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
  }

  Future<void> _poll() async {
    if (_polling || !mounted) return;
    _polling = true;
    final api = context.read<DocumentApi>();

    try {
      final run = await api.getRun(widget.run.id);
      if (!mounted) return;

      _failures = 0;
      setState(() {
        _run = run;
        _connError = null;
      });

      if (run.isFinished) {
        _timer?.cancel();
        context.read<DocumentsProvider>().refresh();
      }

      if (run.status == 'completed') {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => ResultScreen(documentId: widget.documentId)),
          (route) => route.isFirst,
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      _failures++;
      if (_failures >= 3) {
        _timer?.cancel();
        setState(() => _connError = e.message);
      }
    } finally {
      _polling = false;
    }
  }

  void _retryPolling() {
    setState(() {
      _connError = null;
      _failures = 0;
    });
    _startTimer();
    _poll();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final run = _run;

    Widget content;
    if (run?.status == 'failed') {
      content = _Message(
        icon: Icons.error_outline,
        color: theme.colorScheme.error,
        title: 'Naskah gagal dibuat',
        message: run?.errorMessage ?? 'Terjadi kesalahan. Silakan coba lagi.',
        buttonLabel: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
      );
    } else if (_connError != null) {
      content = _Message(
        icon: Icons.wifi_off_rounded,
        color: theme.colorScheme.error,
        title: 'Koneksi terputus',
        message: '$_connError\nProses di server mungkin masih berjalan.',
        buttonLabel: 'Cek lagi',
        onPressed: _retryPolling,
      );
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 24),
          Text(
            run?.status == 'queued' ? 'Menunggu giliran...' : 'AI sedang menulis naskah...',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Biasanya sekitar setengah sampai satu menit. Mohon tetap di layar ini sampai selesai.',
            textAlign: TextAlign.center,
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Membuat naskah')),
      body: Center(child: Padding(padding: const EdgeInsets.all(24), child: content)),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 56, color: color),
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(onPressed: onPressed, child: Text(buttonLabel)),
      ],
    );
  }
}
