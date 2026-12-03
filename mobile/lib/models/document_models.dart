class DocumentInfo {
  const DocumentInfo({
    required this.id,
    required this.originalName,
    required this.fileType,
    required this.totalSections,
    required this.warnings,
    required this.status,
    this.createdAt,
  });

  final int id;
  final String originalName;
  final String fileType;
  final int totalSections;
  final List<String> warnings;
  final String status;
  final DateTime? createdAt;

  factory DocumentInfo.fromJson(Map<String, dynamic> j) => DocumentInfo(
        id: j['id'] as int,
        originalName: j['original_name'] as String,
        fileType: j['file_type'] as String,
        totalSections: j['total_sections'] as int,
        warnings: (j['warnings'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        status: j['status'] as String,
        createdAt: DateTime.tryParse(
          (j['created_at'] as String?) ?? '',
        )?.toLocal(),
      );
}

class SectionItem {
  const SectionItem({
    required this.id,
    required this.position,
    required this.title,
    required this.sourceText,
    required this.charCount,
  });

  final int id;
  final int position;
  final String title;
  final String sourceText;
  final int charCount;

  factory SectionItem.fromJson(Map<String, dynamic> j) => SectionItem(
        id: j['id'] as int,
        position: j['position'] as int,
        title: (j['title'] as String?) ?? 'Bagian ${j['position']}',
        sourceText: j['source_text'] as String,
        charCount: j['char_count'] as int,
      );
}

class RunInfo {
  const RunInfo({
    required this.id,
    required this.documentId,
    required this.status,
    this.errorCode,
    this.errorMessage,
  });

  final int id;
  final int documentId;
  final String status;
  final String? errorCode;
  final String? errorMessage;

  bool get isFinished => status == 'completed' || status == 'failed';

  factory RunInfo.fromJson(Map<String, dynamic> j) => RunInfo(
        id: j['id'] as int,
        documentId: j['document_id'] as int,
        status: j['status'] as String,
        errorCode: j['error_code'] as String?,
        errorMessage: j['error_message'] as String?,
      );
}

class ScriptItem {
  const ScriptItem({
    required this.id,
    required this.position,
    required this.title,
    required this.scriptText,
    required this.isEdited,
    required this.wordCount,
  });

  final int id;
  final int position;
  final String title;
  final String scriptText;
  final bool isEdited;
  final int wordCount;

  factory ScriptItem.fromJson(Map<String, dynamic> j) => ScriptItem(
        id: j['id'] as int,
        position: j['position'] as int,
        title: (j['title'] as String?) ?? 'Bagian ${j['position']}',
        scriptText: j['script_text'] as String,
        isEdited: j['is_edited'] as bool,
        wordCount: j['word_count'] as int,
      );
}

class UsageInfo {
  const UsageInfo({required this.limit, required this.used, required this.remaining});

  final int limit;
  final int used;
  final int remaining;

  factory UsageInfo.fromJson(Map<String, dynamic> j) => UsageInfo(
        limit: j['limit'] as int,
        used: j['used'] as int,
        remaining: j['remaining'] as int,
      );
}