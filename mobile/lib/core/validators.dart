class Validators {
  static String? required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label wajib diisi.' : null;

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email wajib diisi.';
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
    return ok ? null : 'Format email tidak valid.';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password wajib diisi.';
    return v.length < 8 ? 'Password minimal 8 karakter.' : null;
  }
}