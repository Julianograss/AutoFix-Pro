/// Credenciais do Supabase fornecidas durante a compilação.
/// Configure SUPABASE_URL e SUPABASE_ANON_KEY nas variáveis de ambiente
/// da Vercel. Nunca use a chave service_role no aplicativo cliente.
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://aadwxblonbgyhpahwzfr.supabase.co',
  );
  
  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_TDn908OknR9siH9OL-nN6Q_zObR4LU8',
  );

  /// Sem as duas variáveis, o app abre em modo demonstração.
  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}