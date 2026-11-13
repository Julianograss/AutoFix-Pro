import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../models/service_order.dart';
import '../models/vehicle.dart';
import '../models/app_user.dart';
import 'order_chat_dialog.dart';

class ClientPortalPage extends StatelessWidget {
  const ClientPortalPage({
    super.key,
    required this.store,
    required this.user,
    required this.onLogout,
  });

  final AppStore store;
  final AppUser user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final clientId = user.clientId;
    final matchingClients = store.clients.where((item) => item.id == clientId).toList();
    final client = matchingClients.isEmpty ? null : matchingClients.first;
    if (client == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('AutoFix Pro'), actions: [_LogoutButton(name: user.name, onLogout: onLogout)]),
        body: const Center(child: Text('Não foi possível localizar o cadastro deste cliente.')),
      );
    }

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final vehicles = store.vehicles.where((vehicle) => vehicle.clientId == client.id).toList();
        final orders = store.ordersForClient(client.id);
        final pending = orders.where((order) => order.status == OrderStatus.awaitingApproval && order.total > 0).length;
        final active = orders.where((order) => order.status == OrderStatus.inProgress || order.status == OrderStatus.waitingForParts).length;
        return Scaffold(
          appBar: AppBar(
            title: Row(children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: const Color(0xFFF97316), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.car_repair, color: Colors.white, size: 21)),
              const SizedBox(width: 10),
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('AutoFix Pro', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)), Text('Área do cliente', style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1), fontWeight: FontWeight.w400))]),
            ]),
            actions: [_LogoutButton(name: user.name, onLogout: onLogout)],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF13243A), Color(0xFF24466A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Olá,', style: TextStyle(color: Color(0xFFCBD5E1))),
                      Text(client.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 25)),
                      const SizedBox(height: 7),
                      const Text('Acompanhe seus atendimentos e converse com a oficina por aqui.', style: TextStyle(color: Color(0xFFE2E8F0))),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF97316), foregroundColor: Colors.white),
                        onPressed: () => _showRequestDialog(context, store, client.id, vehicles),
                        icon: const Icon(Icons.add),
                        label: const Text('Solicitar atendimento'),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(builder: (context, constraints) {
                    final compact = constraints.maxWidth < 560;
                    final cards = [
                      _MetricCard(label: 'Meus veículos', value: '${vehicles.length}', icon: Icons.directions_car_outlined),
                      _MetricCard(label: 'Em andamento', value: '$active', icon: Icons.build_circle_outlined),
                      _MetricCard(label: 'Orçamentos pendentes', value: '$pending', icon: Icons.request_quote_outlined),
                    ];
                    return compact
                        ? Column(children: cards.map((card) => Padding(padding: const EdgeInsets.only(bottom: 8), child: card)).toList())
                        : Row(children: cards.map((card) => Expanded(child: Padding(padding: const EdgeInsets.only(right: 10), child: card))).toList());
                  }),
                  const SizedBox(height: 24),
                  _sectionTitle(context, 'Meus veículos', Icons.directions_car_outlined),
                  const SizedBox(height: 10),
                  if (vehicles.isEmpty)
                    const _EmptyPanel(text: 'Você ainda não possui veículos cadastrados.')
                  else
                    Wrap(spacing: 12, runSpacing: 12, children: vehicles.map((vehicle) => _VehicleCard(vehicle: vehicle)).toList()),
                  const SizedBox(height: 26),
                  _sectionTitle(context, 'Minhas ordens de serviço', Icons.assignment_outlined),
                  const SizedBox(height: 10),
                  if (orders.isEmpty)
                    const _EmptyPanel(text: 'Você ainda não possui ordens de serviço. Solicite um atendimento para começar.')
                  else
                    ...orders.map((order) => _ClientOrderCard(
                      order: order,
                      vehicle: store.vehicleForOrder(order),
                      onOpen: () => _showOrderDetails(context, store, order, client.name),
                    )),
                  const SizedBox(height: 18),
                  Text('Versão demonstrativa: mensagens e alterações ficam em memória e são apagadas ao fechar o aplicativo.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _sectionTitle(BuildContext context, String title, IconData icon) => Row(children: [Icon(icon, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 9), Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))]);

  Future<void> _showRequestDialog(BuildContext context, AppStore store, String clientId, List<Vehicle> vehicles) async {
    if (vehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cadastre um veículo com a oficina antes de solicitar atendimento.')));
      return;
    }
    final formKey = GlobalKey<FormState>();
    final defectController = TextEditingController();
    String selectedVehicleId = vehicles.first.id;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Solicitar atendimento'),
        content: SizedBox(width: 460, child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: selectedVehicleId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Veículo', border: OutlineInputBorder()),
            items: vehicles.map((vehicle) => DropdownMenuItem(value: vehicle.id, child: Text('${vehicle.plate} • ${vehicle.displayName}', overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (value) => setDialogState(() => selectedVehicleId = value ?? selectedVehicleId),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: defectController,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Descreva o problema', hintText: 'Ex.: barulho ao frear, dificuldade para ligar...', border: OutlineInputBorder(), alignLabelWithHint: true),
            validator: (value) => value == null || value.trim().isEmpty ? 'Descreva o problema.' : null,
          ),
          const SizedBox(height: 10),
          const Text('Nesta versão inicial, o pedido é enviado por texto. O envio de fotos será conectado ao armazenamento do Supabase em uma etapa posterior.', style: TextStyle(fontSize: 12)),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton.icon(onPressed: () async {
            if (!formKey.currentState!.validate()) return;
            try {
              final order = await store.createClientRequest(clientId: clientId, vehicleId: selectedVehicleId, reportedDefect: defectController.text);
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Solicitação ${order.protocol} enviada à oficina.')));
            } on StateError catch (error) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
            }
          }, icon: const Icon(Icons.send), label: const Text('Enviar solicitação')),
        ],
      )),
    );
    defectController.dispose();
  }

  Future<void> _showOrderDetails(BuildContext context, AppStore store, ServiceOrder initialOrder, String clientName) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AnimatedBuilder(animation: store, builder: (_, __) => StatefulBuilder(builder: (dialogContext, setDialogState) {
        final order = store.orders.firstWhere((item) => item.id == initialOrder.id, orElse: () => initialOrder);
        final vehicle = store.vehicleForOrder(order);
        final updates = store.updatesForOrder(order.id).reversed.toList();
        final waitingQuote = order.status == OrderStatus.awaitingApproval && order.total > 0;
        return AlertDialog(
          title: Row(children: [Expanded(child: Text(order.protocol)), _ClientStatusBadge(order: order)]),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${vehicle?.displayName ?? 'Veículo'} • ${vehicle?.plate ?? ''}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              _blockTitle(context, 'Problema informado'),
              Text(order.reportedDefect),
              if (order.technicalReport.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                _blockTitle(context, 'Diagnóstico da oficina'),
                Text(order.technicalReport),
              ],
              const Divider(height: 26),
              _blockTitle(context, 'Orçamento'),
              ...order.items.map((item) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [Expanded(child: Text('${item.partName} × ${item.quantity}')), Text(money(item.subtotal), style: const TextStyle(fontWeight: FontWeight.w700))]))),
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [const Expanded(child: Text('Mão de obra')), Text(money(order.laborSubtotal))])),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Total', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)), Text(money(order.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))]),
              if (order.quoteApproved) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Orçamento aprovado pelo cliente.', style: TextStyle(color: Color(0xFF166534), fontWeight: FontWeight.w700)))
              else if (order.quoteDeclined) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Você recusou este orçamento: ${order.quoteDeclineReason}', style: const TextStyle(color: Color(0xFF9A3412), fontWeight: FontWeight.w700))),
              const Divider(height: 26),
              _blockTitle(context, 'Acompanhamento'),
              if (updates.isEmpty) const Text('Ainda não há atualizações.')
              else ...updates.map((update) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.check_circle_outline, size: 18, color: Color(0xFF2563EB))),
                const SizedBox(width: 9),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(update.title, style: const TextStyle(fontWeight: FontWeight.w800)), Text(update.description), Text('${dateLabel(update.createdAt)} • ${_timeLabel(update.createdAt)} • ${update.actor}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))])),
              ]))),
              if (order.quoteDeclined && !order.quoteApproved) const Padding(padding: EdgeInsets.only(top: 8), child: Text('A oficina precisa revisar o orçamento e enviar uma nova proposta.', style: TextStyle(color: Color(0xFF9A3412), fontWeight: FontWeight.w700))),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () => showDialog<void>(context: context, builder: (_) => OrderChatDialog(store: store, orderId: order.id, senderName: clientName, senderRole: 'client')),
                icon: const Icon(Icons.forum_outlined),
                label: Text('Conversar com a oficina (${store.messagesForOrder(order.id).length})'),
              ),
              if (waitingQuote && !order.quoteApproved && !order.quoteDeclined) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: order.total <= 0 ? null : () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await store.approveQuoteAndStart(order.id);
                      setDialogState(() {});
                      messenger.showSnackBar(const SnackBar(content: Text('Orçamento aprovado. A oficina já pode iniciar o serviço.')));
                    } on StateError catch (error) {
                      messenger.showSnackBar(SnackBar(content: Text(error.message.toString())));
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Aprovar orçamento'),
                )),
                const SizedBox(height: 6),
                SizedBox(width: double.infinity, child: OutlinedButton.icon(
                  onPressed: () => _showDeclineDialog(context, store, order, () => setDialogState(() {})),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Recusar orçamento'),
                )),
              ],
            ])),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar'))],
        );
      })),
    );
  }

  Future<void> _showDeclineDialog(BuildContext context, AppStore store, ServiceOrder order, VoidCallback refresh) async {
    final reason = TextEditingController();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Recusar orçamento'),
      content: SizedBox(width: 420, child: TextField(controller: reason, maxLines: 3, decoration: const InputDecoration(labelText: 'Motivo ou observação', border: OutlineInputBorder(), alignLabelWithHint: true))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Voltar')),
        FilledButton(onPressed: () async {
          try {
            await store.declineQuote(order.id, reason.text);
            Navigator.pop(dialogContext);
            refresh();
          } on StateError catch (error) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
          }
        }, child: const Text('Confirmar recusa')),
      ],
    ));
    reason.dispose();
  }

  static Widget _blockTitle(BuildContext context, String title) => Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900)));
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.name, required this.onLogout});
  final String name;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Conta',
    onSelected: (value) { if (value == 'logout') onLogout(); },
    itemBuilder: (_) => const [PopupMenuItem(value: 'logout', child: Row(children: [Icon(Icons.logout), SizedBox(width: 10), Text('Sair da conta')]))],
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [const Icon(Icons.account_circle_outlined), const SizedBox(width: 7), Text(name), const SizedBox(width: 4), const Icon(Icons.arrow_drop_down)])),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(elevation: 0, child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [CircleAvatar(backgroundColor: Theme.of(context).colorScheme.primaryContainer, child: Icon(icon, color: Theme.of(context).colorScheme.primary)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)), Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))]))])));
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({required this.vehicle});
  final Vehicle vehicle;
  @override
  Widget build(BuildContext context) => SizedBox(width: 285, child: Card(elevation: 0, child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [const Icon(Icons.directions_car_filled_outlined, size: 30), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(vehicle.displayName, style: const TextStyle(fontWeight: FontWeight.w800)), Text('${vehicle.plate} • ${vehicle.kilometers} km', style: Theme.of(context).textTheme.bodySmall)]))]))));
}

class _ClientOrderCard extends StatelessWidget {
  const _ClientOrderCard({required this.order, required this.vehicle, required this.onOpen});
  final ServiceOrder order;
  final Vehicle? vehicle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final status = order.status == OrderStatus.awaitingApproval && order.total <= 0.009 ? 'Aguardando avaliação' : order.status.label;
    final needsApproval = order.status == OrderStatus.awaitingApproval && order.total > 0;
    return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 10), child: InkWell(onTap: onOpen, borderRadius: BorderRadius.circular(14), child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      Row(children: [const CircleAvatar(child: Icon(Icons.car_repair)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(order.protocol, style: const TextStyle(fontWeight: FontWeight.w900)), Text('${vehicle?.displayName ?? 'Veículo'} • ${vehicle?.plate ?? ''}', style: Theme.of(context).textTheme.bodySmall)])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: needsApproval ? const Color(0xFFFFEDD5) : const Color(0xFFE5EDF7), borderRadius: BorderRadius.circular(20)), child: Text(status, style: TextStyle(color: needsApproval ? const Color(0xFF9A3412) : const Color(0xFF1D4ED8), fontWeight: FontWeight.w800, fontSize: 11))),
      ]),
      const SizedBox(height: 12),
      Align(alignment: Alignment.centerLeft, child: Text(order.reportedDefect, maxLines: 2, overflow: TextOverflow.ellipsis)),
      const SizedBox(height: 10),
      Row(children: [Expanded(child: Text('Aberta em ${dateLabel(order.openedAt)}', style: Theme.of(context).textTheme.bodySmall)), Text(order.total > 0 ? money(order.total) : 'Orçamento pendente', style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(width: 8), const Icon(Icons.chevron_right)]),
      if (needsApproval) const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(top: 8), child: Text('Ação necessária: revise e aprove o orçamento.', style: TextStyle(color: Color(0xFF9A3412), fontWeight: FontWeight.w700, fontSize: 12)))),
    ]))));
  }
}

class _ClientStatusBadge extends StatelessWidget {
  const _ClientStatusBadge({required this.order});
  final ServiceOrder order;
  @override
  Widget build(BuildContext context) {
    final label = order.status == OrderStatus.awaitingApproval && order.total <= 0.009 ? 'Aguardando avaliação' : order.status.label;
    return Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(20)), child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11), overflow: TextOverflow.ellipsis)));
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(width: double.infinity, padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)), child: Text(text, textAlign: TextAlign.center));
}

String _timeLabel(DateTime date) => '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
