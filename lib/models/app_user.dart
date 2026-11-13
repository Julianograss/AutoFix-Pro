class AppUser {
  const AppUser({
    required this.name,
    required this.email,
    required this.role,
    this.clientId,
  });

  final String name;
  final String email;

  /// 'admin', 'technician' ou 'client'.
  final String role;
  final String? clientId;

  bool get isClient => role == 'client';
}
