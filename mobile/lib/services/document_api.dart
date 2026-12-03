
import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../models/document_models.dart';

class UploadResult {
  const UploadResult(this.document, this.sections);

  final DocumentInfo document;
  final List<SectionItem> sections;
}

class DocumentApi {
  DocumentApi(this._api);

  final ApiClient _api;

  Future<UploadResult> upload(
    String path,
    String filename, {
    void Function(double progress)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(path, filename: filename),
    });

    final res = await _api.upload(
      '/documents',
      form,
      onSendProgress: (sent, total) {
        if (total > 0) onProgress?.call(sent / total);
      },
    );

    final data = res['data'] as Map<String, dynamic>;
    return UploadResult(
      DocumentInfo.fromJson(data['document'] as Map<String, dynamic>),
      (data['sections'] as List)
          .map((e) => SectionItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<RunInfo> generate(int documentId, String style, int minutes) async {
    final res = await _api.request(
      'POST',
      '/documents/$documentId/generate',
      data: {'style': style, 'target_minutes': minutes},
    );
    return RunInfo.fromJson(res['data']['run'] as Map<String, dynamic>);
  }

  Future<RunInfo> getRun(int runId) async {
    final res = await _api.request('GET', '/generation-runs/$runId');
    return RunInfo.fromJson(res['data']['run'] as Map<String, dynamic>);
  }

  Future<ScriptsResult> getScripts(int documentId) async {
    final res = await _api.request('GET', '/documents/$documentId/scripts');
    final data = res['data'] as Map<String, dynamic>;
    final run = data['run'] as Map<String, dynamic>?;

    return ScriptsResult(
      (data['items'] as List).map((e) => ScriptItem.fromJson(e as Map<String, dynamic>)).toList(),
      (run?['target_minutes'] as int?) ?? 0,
    );
  }

  Future<ScriptItem> updateScript(int scriptId, String text) async {
    final res = await _api.request(
      'PATCH',
      '/scripts/$scriptId',
      data: {'script_text': text},
    );
    return ScriptItem.fromJson(res['data']['script'] as Map<String, dynamic>);
  }

  // Mengambil daftar seluruh dokumen
  Future<List<DocumentInfo>> listDocuments() async {
    final res = await _api.request('GET', '/documents');
    return (res['data']['items'] as List)
        .map((e) => DocumentInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // Mengambil dokumen beserta bagian-bagiannya
  Future<UploadResult> getSections(int documentId) async {
    final res = await _api.request(
      'GET',
      '/documents/$documentId/sections',
    );

    final data = res['data'] as Map<String, dynamic>;

    return UploadResult(
      DocumentInfo.fromJson(data['document'] as Map<String, dynamic>),
      (data['sections'] as List)
          .map((e) => SectionItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  // Menghapus dokumen
  Future<void> deleteDocument(int documentId) async {
    await _api.request('DELETE', '/documents/$documentId');
  }

  Future<UsageInfo> getUsage() async {
    final res = await _api.request('GET', '/usage');
    return UsageInfo.fromJson(res['data']['usage'] as Map<String, dynamic>);
  }
}

class ScriptsResult {
  const ScriptsResult(this.items, this.targetMinutes);

  final List<ScriptItem> items;
  final int targetMinutes;
}
