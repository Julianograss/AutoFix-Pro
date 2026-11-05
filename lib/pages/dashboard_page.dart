import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../models/service_order.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.store, required this.onOpenOrders, required this.onOpenParts});

  final AppStore store;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenParts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recentOrders = store.orders.take(4).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Visão geral', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text('Resumo da operação da oficina AutoFix Pro.', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 22),
          LayoutBuilder(builder: (context, constraints) {
            final columns = constraints.maxWidth > 1050 ? 4 : constraints.maxWidth > 600 ? 2 : 1;
            final cards = [
              _MetricCard(title: 'Ordens abertas', value: '${store.openOrdersCount}', icon: Icons.assignment_outlined, color: const Color(0xFF1D4ED8), subtitle: 'Em andamento ou pendentes'),
              _MetricCard(title: 'Clientes', value: '${store.clients.length}', icon: Icons.people_alt_outlined, color: const Color(0xFF0F766E), subtitle: 'Cadastros realizados'),
              _MetricCard(title: 'Peças em alerta', value: '${store.lowStockCount}', icon: Icons.inventory_2_outlined, color: const Color(0xFFEA580C), subtitle: 'No estoque mínimo ou abaixo'),
              _MetricCard(title: 'Recebido', value: money(store.receivedAmount), icon: Icons.payments_outlined, color: const Color(0xFF7C3AED), subtitle: 'Pagamentos registrados'),
            ];
            return GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: columns == 1 ? 2.0 : 1.55,
              children: cards,
            );
          }),
          const SizedBox(height: 24),
          LayoutBuilder(builder: (context, constraints) {
            final stack = constraints.maxWidth < 800;
            final recent = _RecentOrders(orders: recentOrders, store: store, onSeeAll: onOpenOrders);
            final quick = _QuickActions(onOpenOrders: onOpenOrders, onOpenParts: onOpenParts);
            if (stack) {
              return Column(children: [recent, const SizedBox(height: 16), quick]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: recent), const SizedBox(width: 16), Expanded(flex: 2, child: quick)]);
          }),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: theme.colorScheme.primaryContainer.withOpacity(.55), borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(child: Text('Versão demonstrativa: os registros estão em memória. Ao fechar o aplicativo, os dados de exemplo são restaurados. A integração com banco de dados é uma próxima etapa.', style: theme.textTheme.bodyMedium)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.title, required this.value, required this.icon, required this.color, required this.subtitle});
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: theme.colorScheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)), const Spacer(), Icon(Icons.trending_up, size: 18, color: theme.colorScheme.onSurfaceVariant)]),
          const SizedBox(height: 14),
          Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class _RecentOrders extends StatelessWidget {
  const _RecentOrders({required this.orders, required this.store, required this.onSeeAll});
  final List<ServiceOrder> orders;
  final AppStore store;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: theme.colorScheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text('Ordens recentes', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))), TextButton(onPressed: onSeeAll, child: const Text('Ver todas'))]),
          const SizedBox(height: 8),
          if (orders.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: Text('Nenhuma ordem cadastrada.'))),
          ...orders.map((order) {
            final vehicle = store.vehicleForOrder(order);
            final client = vehicle == null ? null : store.clientForVehicle(vehicle);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(backgroundColor: theme.colorScheme.primaryContainer, child: Icon(Icons.directions_car_outlined, color: theme.colorScheme.primary)),
              title: Text('${order.protocol} · ${vehicle?.plate ?? 'Sem veículo'}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${client?.name ?? 'Cliente'} • ${order.status.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Text(money(order.total), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            );
          }),
        ]),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onOpenOrders, required this.onOpenParts});
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenParts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: theme.colorScheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Ações rápidas', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _ActionTile(icon: Icons.add_task, title: 'Nova ordem de serviço', subtitle: 'Registrar um veículo para atendimento', onTap: onOpenOrders),
          const SizedBox(height: 10),
          _ActionTile(icon: Icons.add_box_outlined, title: 'Gerenciar peças', subtitle: 'Consultar estoque e cadastrar itens', onTap: onOpenParts),
          const SizedBox(height: 10),
          _ActionTile(icon: Icons.warning_amber_rounded, title: 'Verificar estoque baixo', subtitle: 'Repor peças no mínimo ou abaixo', onTap: onOpenParts),
        ]),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: theme.colorScheme.outlineVariant), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [Icon(icon, color: theme.colorScheme.primary), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 3), Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))])), const Icon(Icons.chevron_right)],),
      ),
    );
  }
}
