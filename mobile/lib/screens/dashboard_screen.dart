
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_exception.dart';
import '../core/theme.dart';
import '../models/document_models.dart';
import '../providers/auth_provider.dart';
import '../providers/documents_provider.dart';
import '../services/document_api.dart';
import '../widgets/error_banner.dart';
import '../widgets/status_chip.dart';
import 'preview_screen.dart';
import 'result_screen.dart';
import 'upload_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int? _openingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<DocumentsProvider>();
      provider.clear();
      provider.refresh();
    });
  }

  String _date(DateTime? d) {
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _open(DocumentInfo doc) async {
    if (_openingId != null) return;

    if (doc.status == 'completed') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(documentId: doc.id),
        ),
      );
      return;
    }

    final api = context.read<DocumentApi>();
    setState(() => _openingId = doc.id);

    try {
      final result = await api.getSections(doc.id);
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.fullMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }

  Future<void> _confirmDelete(DocumentInfo doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus dokumen?'),
        content: Text(
          '"${doc.originalName}" beserta seluruh naskahnya akan dihapus dan tidak dapat dikembalikan.',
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final provider = context.read<DocumentsProvider>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      await provider.delete(doc.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Dokumen dihapus.')),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.fullMessage)),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Anda perlu masuk lagi untuk membuka riwayat naskah.',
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
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  Widget _header(ThemeData theme, String name) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: kBrandPrimary.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Halo, $name!',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Unggah dokumen PPTX atau DOCX, lalu dapatkan naskah presentasi yang siap dipakai.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: kBrandPrimary,
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Buat naskah baru'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const UploadScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quotaCard(ThemeData theme, UsageInfo u) {
    final scheme = theme.colorScheme;
    final empty = u.remaining <= 0;
    final low = !empty && u.remaining == 1 && u.limit > 1;
    final color = empty
        ? scheme.error
        : (low
            ? const Color(0xFFB45309)
            : const Color(0xFF15803D));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              empty
                  ? Icons.hourglass_bottom_rounded
                  : Icons.bolt_rounded,
              color: color,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    empty
                        ? 'Jatah naskah hari ini habis'
                        : 'Sisa jatah naskah hari ini: ${u.remaining} dari ${u.limit}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: u.limit == 0 ? 0 : u.remaining / u.limit,
                      minHeight: 6,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.12),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Jatah diperbarui setiap tengah malam (WIB).',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _docTile(ThemeData theme, DocumentInfo d) {
    final isPptx = d.fileType == 'pptx';
    final color = isPptx
        ? const Color(0xFFEA580C)
        : const Color(0xFF2563EB);
    final unit = isPptx ? 'slide' : 'bagian';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(d),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isPptx
                        ? Icons.slideshow_rounded
                        : Icons.description_rounded,
                    color: color,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.originalName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusChip(d.status),
                          Text(
                            '${d.totalSections} $unit',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _date(d.createdAt),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _openingId == d.id
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    : PopupMenuButton<String>(
                        tooltip: 'Opsi',
                        onSelected: (v) {
                          if (v == 'delete') _confirmDelete(d);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Hapus'),
                          ),
                        ],
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthProvider>().user;
    final docs = context.watch<DocumentsProvider>();

    Widget history;
    if (docs.loading && docs.items.isEmpty) {
      history = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    } else if (docs.error != null && docs.items.isEmpty) {
      history = Column(
        children: [
          ErrorBanner(docs.error!),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: docs.refresh,
            child: const Text('Coba lagi'),
          ),
        ],
      );
    } else if (docs.items.isEmpty) {
      history = Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 32,
            horizontal: 24,
          ),
          child: Center(
            child: Column(
              children: [
                Icon(
                  Icons.auto_stories_outlined,
                  size: 48,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 12),
                Text(
                  'Belum ada dokumen',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Mulai dengan menekan "Buat naskah baru".',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      history = Column(
        children: [
          if (docs.error != null) ...[
            ErrorBanner(docs.error!),
            const SizedBox(height: 12),
          ],
          for (final d in docs.items) _docTile(theme, d),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('PresentMate'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: docs.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _header(theme, user?.name ?? ''),
            if (docs.usage != null) ...[
              const SizedBox(height: 14),
              _quotaCard(theme, docs.usage!),
            ],
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Riwayat',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (docs.items.isNotEmpty)
                  Text(
                    '${docs.items.length} dokumen',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            history,
          ],
        ),
      ),
    );
  }
}
