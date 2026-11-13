import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_user.dart';

/// Autenticação usada pela tela de login. Erros são lançados como [StateError]
/// com mensagem pronta para exibir ao usuário.
abstract class AuthService {
  bool get isDemo;
  Future<AppUser?> restoreSession();
  Future<AppUser> signIn(String email, String password);

  /// Retorna a mensagem a ser mostrada após criar a conta.
  Future<String> signUp({required String name, required String email, required String password});
  Future<void> signOut();
}

/// Modo demonstração (sem Supabase configurado).
class DemoAuthService implements AuthService {
  static const _accounts = <String, Map<String, String>>{
    'admin@autofixpro.com': {'password': 'admin123', 'name': 'Administrador', 'role': 'admin'},
    'cliente@autofixpro.com': {'password': 'cliente123', 'name': 'Mariana Costa', 'role': 'client', 'clientId': 'c1'},
  };

  @override
  bool get isDemo => true;

  @override
  Future<AppUser?> restoreSession() async => null;

  @override
  Future<AppUser> signIn(String email, String password) async {
    final account = _accounts[email.trim().toLowerCase()];
    if (account == null || account['password'] != password) throw StateError('E-mail ou senha incorretos.');
    return AppUser(name: account['name']!, email: email.trim().toLowerCase(), role: account['role']!, clientId: account['clientId']);
  }

  @override
  Future<String> signUp({required String name, required String email, required String password}) async =>
      throw StateError('O cadastro só está disponível com o Supabase conectado.');

  @override
  Future<void> signOut() async {}
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._db);
  final SupabaseClient _db;

  @override
  bool get isDemo => false;

  @override
  Future<AppUser?> restoreSession() async {
    final user = _db.auth.currentUser;
    if (user == null) return null;
    try {
      return await _resolve(user);
    } catch (_) {
      await _db.auth.signOut();
      return null;
    }
  }

  @override
  Future<AppUser> signIn(String email, String password) async {
    try {
      final response = await _db.auth.signInWithPassword(email: email.trim(), password: password);
      final user = response.user;
      if (user == null) throw StateError('Não foi possível entrar. Tente novamente.');
      try {
        return await _resolve(user);
      } catch (_) {
        await _db.auth.signOut();
        rethrow;
      }
    } on AuthException catch (error) {
      throw StateError(_authMessage(error));
    } on PostgrestException catch (error) {
      throw StateError(error.message);
    }
  }

  @override
  Future<String> signUp({required String name, required String email, required String password}) async {
    try {
      final response = await _db.auth.signUp(email: email.trim(), password: password, data: {'full_name': name.trim()});
      if (response.session != null) {
        // Confirmação de e-mail desativada no projeto: encerra a sessão e pede o login.
        await _db.auth.signOut();
        return 'Conta criada! Agora é só entrar com seu e-mail e senha.';
      }
      return 'Enviamos um e-mail de confirmação. Confirme o endereço e depois entre.';
    } on AuthException catch (error) {
      throw StateError(_authMessage(error));
    }
  }

  @override
  Future<void> signOut() => _db.auth.signOut();

  Future<AppUser> _resolve(User user) async {
    final profile = await _db.from('profiles').select('full_name, role, active').eq('id', user.id).maybeSingle();
    final role = profile?['role'] as String?;
    final profileName = (profile?['full_name'] as String?)?.trim();
    final email = user.email ?? '';
    if (profile != null && profile['active'] == false) {
      throw StateError('Sua conta está desativada. Procure um administrador.');
    }
    if (role == 'admin' || role == 'technician') {
      return AppUser(name: (profileName == null || profileName.isEmpty) ? email : profileName, email: email, role: role!);
    }
    final clientId = await _db.rpc('claim_client_account');
    if (clientId == null) {
      throw StateError('Sua conta ainda não está vinculada a um cadastro de cliente. Peça à oficina para cadastrar o seu e-mail e confirme o e-mail da conta.');
    }
    final client = await _db.from('clients').select('name').eq('id', clientId as String).maybeSingle();
    return AppUser(name: (client?['name'] as String?) ?? profileName ?? email, email: email, role: 'client', clientId: clientId);
  }

  String _authMessage(AuthException error) {
    final text = error.message.toLowerCase();
    if (text.contains('invalid login credentials')) return 'E-mail ou senha incorretos.';
    if (text.contains('email not confirmed')) return 'Confirme seu e-mail antes de entrar. Verifique sua caixa de entrada.';
    if (text.contains('already registered')) return 'Este e-mail já está cadastrado.';
    if (text.contains('password')) return 'A senha deve ter pelo menos 6 caracteres.';
    if (text.contains('rate limit')) return 'Muitas tentativas. Aguarde um pouco e tente de novo.';
    return error.message;
  }
}
