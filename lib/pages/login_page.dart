import 'package:flutter/material.dart';

class DemoUser {
  const DemoUser({
    required this.name,
    required this.email,
    required this.role,
    this.clientId,
  });

  final String name;
  final String email;
  final String role;
  final String? clientId;

  bool get isClient => role == 'client';
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin});

  final ValueChanged<DemoUser> onLogin;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _error;

  static const _accounts = <String, Map<String, String>>{
    'admin@autofixpro.com': {
      'password': 'admin123',
      'name': 'Administrador',
      'role': 'admin',
    },
    'cliente@autofixpro.com': {
      'password': 'cliente123',
      'name': 'Mariana Costa',
      'role': 'client',
      'clientId': 'c1',
    },
  };

  void _login() {
    if (!_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim().toLowerCase();
    final account = _accounts[email];
    if (account == null || account['password'] != _passwordController.text) {
      setState(() => _error = 'E-mail ou senha incorretos.');
      return;
    }

    widget.onLogin(DemoUser(
      name: account['name']!,
      email: email,
      role: account['role']!,
      clientId: account['clientId'],
    ));
  }

  void _fillDemo(String email, String password) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = password;
      _error = null;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF97316),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(Icons.car_repair, color: Colors.white, size: 34),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('AutoFix Pro', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 5),
                      Text('Entre para acessar sua área', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 26),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'E-mail', prefixIcon: Icon(Icons.email_outlined)),
                        validator: (value) => value == null || !value.contains('@') ? 'Informe um e-mail válido.' : null,
                        onChanged: (_) => setState(() => _error = null),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Senha',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          ),
                        ),
                        validator: (value) => value == null || value.isEmpty ? 'Informe sua senha.' : null,
                        onChanged: (_) => setState(() => _error = null),
                        onFieldSubmitted: (_) => _login(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(onPressed: _login, icon: const Icon(Icons.login), label: const Text('Entrar')),
                      const SizedBox(height: 24),
                      Text('CONTAS PARA TESTE', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1)),
                      const SizedBox(height: 10),
                      _DemoAccountTile(
                        title: 'Administrador',
                        email: 'admin@autofixpro.com',
                        password: 'admin123',
                        icon: Icons.admin_panel_settings_outlined,
                        onTap: () => _fillDemo('admin@autofixpro.com', 'admin123'),
                      ),
                      const SizedBox(height: 8),
                      _DemoAccountTile(
                        title: 'Cliente de demonstração',
                        email: 'cliente@autofixpro.com',
                        password: 'cliente123',
                        icon: Icons.person_outline,
                        onTap: () => _fillDemo('cliente@autofixpro.com', 'cliente123'),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Acesso demonstrativo: as contas e os dados ficam somente neste aplicativo. A autenticação do Supabase ainda não está conectada.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({required this.title, required this.email, required this.password, required this.icon, required this.onTap});

  final String title;
  final String email;
  final String password;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.55),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(icon),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), Text(email, style: Theme.of(context).textTheme.bodySmall)])),
            const Icon(Icons.arrow_forward_ios, size: 14),
          ]),
        ),
      ),
    );
  }
}
