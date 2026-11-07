import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/document_models.dart';
import '../services/document_api.dart';

class DocumentsProvider extends ChangeNotifier {
  DocumentsProvider(this._api);

  final DocumentApi _api;

  List<DocumentInfo> items = [];
  bool loading = false;
  String? error;

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      items = await _api.listDocuments();
    } on ApiException catch (e) {
      error = e.fullMessage;
    }

    loading = false;
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await _api.deleteDocument(id);
    items = items.where((d) => d.id != id).toList();
    notifyListeners();
  }

  /// Dipanggil saat dashboard dibuka agar data akun sebelumnya tidak sempat tampil.
  void clear() {
    items = [];
    error = null;
    notifyListeners();
  }
}