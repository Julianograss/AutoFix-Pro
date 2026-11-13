/// Credenciais do Supabase, informadas na compilação (nunca no código):
///   flutter run --dart-define-from-file=env.json
/// ou
///   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
/// Use apenas a chave "anon" (pública). Jamais use a "service_role" no app.
class SupabaseConfig {
  static const String url = String.fromEnvironment('https://aadwxblonbgyhpahwzfr.supabase.co');
  static const String anonKey = String.fromEnvironment('sb_publishable_TDn908OknR9siH9OL-nN6Q_zObR4LU8');

  /// Sem as duas variáveis, o app abre em modo demonstração (dados em memória).
  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
