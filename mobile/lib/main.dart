import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/prefs.dart';
import 'core/theme.dart';
import 'providers/auth_provider.dart';
import 'providers/documents_provider.dart';
import 'screens/auth_gate.dart';
import 'services/document_api.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final tokens = TokenStorage();
  final api = ApiClient(tokens);
  final documentApi = DocumentApi(api);

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<DocumentApi>.value(value: documentApi),
        Provider<AppPrefs>(create: (_) => AppPrefs()),
        ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(api, tokens)..init()),
        ChangeNotifierProvider<DocumentsProvider>(create: (_) => DocumentsProvider(documentApi)),
      ],
      child: const PresentMateApp(),
    ),
  );
}

class PresentMateApp extends StatelessWidget {
  const PresentMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PresentMate',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const AuthGate(),
    );
  }
}