import 'dart:async';


import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/prefs.dart';
import '../core/theme.dart';
import '../models/document_models.dart';

String formatClock(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final m = total ~/ 60;
  final s = total % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

const _green = Color(0xFF15803D);
const _amber = Color(0xFFB45309);
const _blue = Color(0xFF2563EB);

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.items, required this.targetMinutes});

  final List<ScriptItem> items;
  final int targetMinutes;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late final List<Duration> _spent = List<Duration>.filled(widget.items.length, Duration.zero);

  Timer? _ticker;
  DateTime? _lastTick;
  bool _running = false;
  bool _finished = false;
  int _index = 0;
  double _fontSize = 22;

  Duration get _total => _spent.fold(Duration.zero, (a, b) => a + b);
  Duration get _target => Duration(minutes: widget.targetMinutes);

  @override
  void initState() {
    super.initState();
    _loadFont();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadFont() async {
    final size = await context.read<AppPrefs>().readerFontSize();
    if (!mounted) return;
    setState(() => _fontSize = size.clamp(18.0, 30.0).toDouble());
  }

  /// Menambahkan waktu yang berlalu sejak tick terakhir ke bagian yang sedang aktif.
  void _accrue() {
    final last = _lastTick;
    if (!_running || last == null) return;
    final now = DateTime.now();
    _spent[_index] += now.difference(last);
    _lastTick = now;
  }

  void _start() {
    setState(() {
      _running = true;
      _finished = false;
      _lastTick = DateTime.now();
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(_accrue);
    });
  }

  void _pause() {
    setState(() {
      _accrue();
      _running = false;
    });
    _ticker?.cancel();
  }

  void _resetNow() {
    _ticker?.cancel();
    setState(() {
      for (var i = 0; i < _spent.length; i++) {
        _spent[i] = Duration.zero;
      }
      _running = false;
      _finished = false;
      _lastTick = null;
      _index = 0;
    });
  }

  Future<void> _reset() async {
    if (_total == Duration.zero) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ulangi dari awal?'),
        content: const Text('Catatan waktu latihan ini akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ulangi'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) _resetNow();
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.items.length) return;
    setState(() {
      _accrue(); // waktu tercatat ke bagian lama sebelum indeks berpindah
      _index = next;
    });
  }

  int get _totalWords => widget.items.fold(0, (sum, e) => sum + e.wordCount);

  Duration _share(int i) {
    final words = _totalWords;
    if (words == 0 || widget.targetMinutes == 0) return Duration.zero;
    return Duration(seconds: (_target.inSeconds * widget.items[i].wordCount / words).round());
  }

  Future<void> _finish() async {
    if (_running) _pause();
    setState(() => _finished = true);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      builder: (ctx) => _SummarySheet(
        items: widget.items,
        spent: List<Duration>.of(_spent),
        shares: [for (var i = 0; i < widget.items.length; i++) _share(i)],
        target: widget.targetMinutes > 0 ? _target : null,
        onReset: () {
          Navigator.pop(ctx);
          _resetNow();
        },
      ),
    );
  }

  Future<bool> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari latihan?'),
        content: const Text('Catatan waktu latihan ini belum disimpan dan akan hilang.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Lanjut latihan')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Latihan baca')),
        body: const Center(child: Text('Tidak ada naskah untuk dilatih.')),
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = items[_index];
    final isLast = _index == items.length - 1;
    final hasTarget = widget.targetMinutes > 0;
    final total = _total;
    final over = hasTarget && total > _target;
    final barColor = over ? _amber : kBrandPrimary;
    final progress = hasTarget
        ? (total.inMilliseconds / _target.inMilliseconds).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final share = _share(_index);

    return PopScope(
      canPop: total == Duration.zero || _finished,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final leave = await _confirmLeave();
        if (leave) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Latihan baca'),
          actions: [
            IconButton(
              tooltip: 'Selesai dan lihat ringkasan',
              icon: const Icon(Icons.flag_rounded),
              onPressed: _finish,
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatClock(total),
                              style: TextStyle(
                                fontSize: 44,
                                fontWeight: FontWeight.w800,
                                color: over ? _amber : scheme.onSurface,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            const Spacer(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  hasTarget ? 'Target ${formatClock(_target)}' : 'Target tidak diketahui',
                                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                if (hasTarget)
                                  Text(
                                    over ? 'Melewati target' : 'Masih dalam target',
                                    style: TextStyle(color: over ? _amber : _green, fontSize: 12),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        if (hasTarget) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 8,
                              color: barColor,
                              backgroundColor: barColor.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                                onPressed: _running ? _pause : _start,
                                icon: Icon(_running ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                label: Text(_running ? 'Jeda' : (total == Duration.zero ? 'Mulai' : 'Lanjut')),
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton.outlined(
                              tooltip: 'Ulangi dari awal',
                              onPressed: total == Duration.zero ? null : _reset,
                              icon: const Icon(Icons.restart_alt_rounded),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: kBrandPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.wordCount} kata'
                            '${hasTarget ? ' · porsi waktu ${formatClock(share)}' : ''}'
                            ' · terpakai ${formatClock(_spent[_index])}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Text('${_index + 1} / ${items.length}', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(_index),
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      item.scriptText,
                      style: TextStyle(fontSize: _fontSize, height: 1.7, color: scheme.onSurface),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                        onPressed: _index > 0 ? () => _go(-1) : null,
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Sebelumnya'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                        onPressed: isLast ? _finish : () => _go(1),
                        icon: Icon(isLast ? Icons.flag_rounded : Icons.arrow_forward_rounded),
                        label: Text(isLast ? 'Selesai' : 'Berikutnya'),
                      ),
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
}

class _SummarySheet extends StatelessWidget {
  const _SummarySheet({
    required this.items,
    required this.spent,
    required this.shares,
    required this.target,
    required this.onReset,
  });

  final List<ScriptItem> items;
  final List<Duration> spent;
  final List<Duration> shares;
  final Duration? target;
  final VoidCallback onReset;

  Duration get _total => spent.fold(Duration.zero, (a, b) => a + b);

  ({String text, Color color}) _overall() {
    final total = _total;
    final t = target;

    if (total == Duration.zero) {
      return (text: 'Belum ada waktu tercatat. Tekan Mulai lalu bacakan naskahmu dengan suara.', color: _blue);
    }
    if (t == null) {
      return (text: 'Total waktu latihan tercatat ${formatClock(total)}.', color: _blue);
    }

    final diff = total - t;
    final ratio = diff.inMilliseconds / t.inMilliseconds;

    if (ratio.abs() <= 0.1) {
      return (text: 'Waktu latihan hampir pas dengan target. Bagus!', color: _green);
    }
    if (diff > Duration.zero) {
      return (
        text: 'Lebih lama ${formatClock(diff)} dari target. Pertimbangkan memangkas atau '
            'meringkas bagian yang paling panjang.',
        color: _amber,
      );
    }
    return (
      text: 'Lebih cepat ${formatClock(-diff)} dari target. Ada ruang untuk berbicara lebih pelan '
          'atau menjelaskan lebih dalam.',
      color: _blue,
    );
  }

  ({String label, Color color}) _verdict(int i) {
    final s = spent[i];
    final share = shares[i];

    if (s == Duration.zero) return (label: 'Belum dilatih', color: Colors.grey);
    if (target == null || share.inSeconds == 0) return (label: 'Tercatat', color: Colors.grey);

    final diff = (s - share).inSeconds.abs();
    final ratio = s.inMilliseconds / share.inMilliseconds;

    if (diff < 10) return (label: 'Sesuai', color: _green);
    if (ratio > 1.3) return (label: 'Lebih lama', color: _amber);
    if (ratio < 0.7) return (label: 'Lebih cepat', color: _blue);
    return (label: 'Sesuai', color: _green);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overall = _overall();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ringkasan latihan', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatClock(_total),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(target != null ? 'dari target ${formatClock(target!)}' : 'total waktu'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: overall.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(overall.text, style: TextStyle(color: overall.color, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final v = _verdict(i);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                items[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Anda ${formatClock(spent[i])}'
                                '${target != null ? ' · porsi ${formatClock(shares[i])}' : ''}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: v.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            v.label,
                            style: TextStyle(color: v.color, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Durasi hanya acuan. Porsi waktu dihitung dari jumlah kata tiap bagian.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: onReset,
                    child: const Text('Ulangi dari awal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}