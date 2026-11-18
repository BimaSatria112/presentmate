import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Preferensi ringan (bukan rahasia): penanda onboarding dan pengaturan mode baca.
class AppPrefs {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  static const _onboardingKey = 'onboarding_done';
  static const _fontSizeKey = 'reader_font_size';
  static const _darkKey = 'reader_dark';

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Gagal menyimpan preferensi tidak boleh mengganggu aplikasi.
    }
  }

  Future<bool> isOnboardingDone() async => (await _read(_onboardingKey)) == '1';

  Future<void> setOnboardingDone() => _write(_onboardingKey, '1');

  Future<double> readerFontSize() async {
    final value = double.tryParse(await _read(_fontSizeKey) ?? '');
    return (value ?? 24.0).clamp(16.0, 44.0).toDouble();
  }

  Future<void> setReaderFontSize(double size) => _write(_fontSizeKey, size.toString());

  Future<bool> readerDark() async => (await _read(_darkKey)) == '1';

  Future<void> setReaderDark(bool dark) => _write(_darkKey, dark ? '1' : '0');
}