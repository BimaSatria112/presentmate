import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_exception.dart';
import '../models/document_models.dart';
import '../services/document_api.dart';
import '../widgets/error_banner.dart';

class EditScriptScreen extends StatefulWidget {
  const EditScriptScreen({super.key, required this.item});

  final ScriptItem item;

  @override
  State<EditScriptScreen> createState() => _EditScriptScreenState();
}

class _EditScriptScreenState extends State<EditScriptScreen> {
  late final TextEditingController _controller = TextEditingController(text: widget.item.scriptText);
  bool _saving = false;
  String? _error;

  bool get _changed => _controller.text != widget.item.scriptText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Naskah tidak boleh kosong.');
      return;
    }

    final api = context.read<DocumentApi>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final updated = await api.updateScript(widget.item.id, text);
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.fullMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan pada naskah ini belum disimpan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Lanjut mengedit')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_changed || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final discard = await _confirmDiscard();
        if (discard) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.item.title, overflow: TextOverflow.ellipsis),
          actions: [
            if (_saving)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              TextButton(onPressed: _changed ? _save : null, child: const Text('Simpan')),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
              Expanded(
                child: TextField(
                  controller: _controller,
                  enabled: !_saving,
                  maxLines: null,
                  expands: true,
                  maxLength: 20000,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(alignLabelWithHint: true, hintText: 'Tulis naskah di sini'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}