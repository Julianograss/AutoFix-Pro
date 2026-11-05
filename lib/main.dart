import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';

import 'data/app_store.dart';
import 'pages/customers_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/orders_page.dart';
import 'pages/parts_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!SupabaseConfig.isConfigured) {
    throw StateError(
      'Configure a URL e a anon/public key em lib/config/supabase_config.dart.',
    );
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  runApp(const AutoFixProApp());
}

class AutoFixProApp extends StatelessWidget {
  const AutoFixProApp({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF13243A);
    const orange = Color(0xFFF97316);
    final colorScheme = ColorScheme.fromSeed(seedColor: orange, brightness: Brightness.light).copyWith(
      primary: navy,
      secondary: orange,
      surface: Colors.white,
      primaryContainer: const Color(0xFFE5EDF7),
      onPrimaryContainer: navy,
      outlineVariant: const Color(0xFFDCE3EB),
    );
    return MaterialApp(
      title: 'AutoFix Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white, elevation: 0),
        filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)))),
        outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)))),
        inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFD5DDE7))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: navy, width: 1.5))),
        cardTheme: const CardThemeData(color: Colors.white, surfaceTintColor: Colors.white),
      ),
      home: const AutoFixShell(),
    );
  }
}

class AutoFixShell extends StatefulWidget {
  const AutoFixShell({super.key});

  @override
  State<AutoFixShell> createState() => _AutoFixShellState();
}

class _AutoFixShellState extends State<AutoFixShell> {
  final AppStore _store = AppStore();
  int _selectedIndex = 0;

  static const _destinations = [
    _Destination('Visão geral', 'Início', Icons.space_dashboard_outlined),
    _Destination('Peças e estoque', 'Estoque', Icons.inventory_2_outlined),
    _Destination('Clientes e veículos', 'Clientes', Icons.people_alt_outlined),
    _Destination('Ordens de serviço', 'Ordens', Icons.assignment_outlined),
  ];

  Widget _selectedPage() => switch (_selectedIndex) {
        0 => DashboardPage(store: _store, onOpenOrders: () => setState(() => _selectedIndex = 3), onOpenParts: () => setState(() => _selectedIndex = 1)),
        1 => PartsPage(store: _store),
        2 => CustomersPage(store: _store),
        _ => OrdersPage(store: _store),
      };

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) => LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: Row(children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFFF97316), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.car_repair, color: Colors.white)),
              const SizedBox(width: 12),
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('AutoFix Pro', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)), Text('Gestão de oficina', style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1), fontWeight: FontWeight.w400))]),
            ]),
            actions: [
              if (wide) Padding(padding: const EdgeInsets.only(right: 20), child: Row(children: [const Icon(Icons.account_circle_outlined, size: 21), const SizedBox(width: 8), const Text('Administrador')]))
              else IconButton(tooltip: 'Administrador', onPressed: () {}, icon: const Icon(Icons.account_circle_outlined)),
            ],
          ),
          body: wide
              ? Row(children: [
                  Container(color: Colors.white, child: NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (index) => setState(() => _selectedIndex = index),
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: Colors.white,
                    indicatorColor: const Color(0xFFFFEDD5),
                    selectedIconTheme: const IconThemeData(color: Color(0xFFEA580C)),
                    selectedLabelTextStyle: const TextStyle(color: Color(0xFF9A3412), fontWeight: FontWeight.w800, fontSize: 12),
                    unselectedLabelTextStyle: const TextStyle(fontSize: 12),
                    destinations: _destinations.map((item) => NavigationRailDestination(icon: Icon(item.icon), selectedIcon: Icon(item.icon), label: Text(item.label))).toList(),
                  )),
                  const VerticalDivider(width: 1, thickness: 1),
                  Expanded(child: _selectedPage()),
                ])
              : _selectedPage(),
          bottomNavigationBar: wide ? null : NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) => setState(() => _selectedIndex = index),
            destinations: _destinations.map((item) => NavigationDestination(icon: Icon(item.icon), selectedIcon: Icon(item.icon), label: item.shortLabel)).toList(),
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }
}

class _Destination {
  const _Destination(this.label, this.shortLabel, this.icon);
  final String label;
  final String shortLabel;
  final IconData icon;
}
