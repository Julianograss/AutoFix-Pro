/// Credenciais do projeto Supabase.
/// Encontre em: Supabase > Project Settings > API.
/// Use a Project URL e a chave anon/public (ou publishable key).
/// NUNCA coloque a chave service_role no aplicativo.
class SupabaseConfig {
  static const String url = 'https://aadwxblonbgyhpahwzfr.supabase.co';
  static const String anonKey = 'sb_publishable_TDn908OknR9siH9OL-nN6Q_zObR4LU8';

  static bool get isConfigured =>
      url.isNotEmpty && anonKey.isNotEmpty;
}
