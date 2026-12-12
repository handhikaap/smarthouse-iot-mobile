/// Data akun pengguna yang sedang masuk (hasil autentikasi dari backend).
class UserAccount {
  final String name;
  final String email;
  final String role;
  final String token;

  const UserAccount({
    required this.name,
    required this.email,
    required this.role,
    required this.token,
  });

  /// Mengambil inisial maksimal 2 huruf untuk avatar profil.
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }
}
