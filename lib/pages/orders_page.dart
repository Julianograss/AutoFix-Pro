import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../models/part.dart';
import '../models/service_order.dart';
import '../models/vehicle.dart';
import 'order_chat_dialog.dart';

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final orders = [...store.orders]..sort((a, b) => b.openedAt.compareTo(a.openedAt));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Ordens de serviço', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text('Abra ordens, adicione peças, aprove orçamentos e acompanhe os reparos.', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant))])),
          const SizedBox(width: 12), FilledButton.icon(onPressed: store.vehicles.isEmpty ? null : () => _showCreateOrderDialog(context), icon: const Icon(Icons.add), label: const Text('Nova OS')),
        ]),
        const SizedBox(height: 18),
        if (orders.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Nenhuma ordem de serviço cadastrada.')))
        else ...orders.map((order) => _OrderCard(order: order, store: store, onOpen: () => _showOrderDetails(context, order.id))),
      ]),
    );
  }

  Future<void> _showCreateOrderDialog(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    String? vehicleId = store.vehicles.first.id;
    final defect = TextEditingController();
    final labor = TextEditingController(text: '0');
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setState) => AlertDialog(
      title: const Text('Abrir ordem de serviço'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: vehicleId, decoration: const InputDecoration(labelText: 'Veículo', border: OutlineInputBorder()), items: store.vehicles.map((vehicle) => DropdownMenuItem(value: vehicle.id, child: Text('${vehicle.plate} • ${vehicle.displayName}', overflow: TextOverflow.ellipsis))).toList(), onChanged: (value) => setState(() => vehicleId = value)),
        const SizedBox(height: 12),
        TextFormField(controller: defect, decoration: const InputDecoration(labelText: 'Defeito relatado / serviço solicitado', border: OutlineInputBorder(), alignLabelWithHint: true), maxLines: 3, validator: (value) => value == null || value.trim().isEmpty ? 'Informe o defeito relatado' : null),
        const SizedBox(height: 12),
        TextFormField(controller: labor, decoration: const InputDecoration(labelText: 'Subtotal da mão de obra (RS)', border: OutlineInputBorder()), keyboardType: const TextInputType.numberWithOptions(decimal: true), validator: (value) { final parsed = _parseOptional(value ?? ''); return parsed == null || parsed < 0 ? 'Informe um valor válido' : null; }),
        const SizedBox(height: 8),
        Text('A OS será criada com status “Aguardando aprovação”. Peças podem ser adicionadas depois.', style: Theme.of(context).textTheme.bodySmall),
      ])))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          await store.createOrder(vehicleId: vehicleId!, reportedDefect: defect.text, laborSubtotal: _parseOptional(labor.text)!);
          Navigator.pop(dialogContext);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ordem de serviço criada.')));
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        }
      }, child: const Text('Criar OS'))],
    )));
    defect.dispose(); labor.dispose();
  }

  Future<void> _showOrderDetails(BuildContext context, String orderId) async {
    await showDialog<void>(context: context, builder: (dialogContext) => AnimatedBuilder(animation: store, builder: (_, __) => StatefulBuilder(builder: (dialogContext, setDialogState) {
      final order = store.orders.firstWhere((item) => item.id == orderId);
      final vehicle = store.vehicleForOrder(order);
      final client = vehicle == null ? null : store.clientForVehicle(vehicle);
      return AlertDialog(
        title: Row(children: [Expanded(child: Text(order.protocol)), const SizedBox(width: 8), _StatusChip(status: order.status, label: order.total <= 0.009 && order.status == OrderStatus.awaitingApproval ? 'Solicitação recebida' : null)]),
        content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          _detailLine('Cliente', client?.name ?? 'Não identificado'),
          _detailLine('Veículo', '${vehicle?.displayName ?? '-'} • ${vehicle?.plate ?? '-'}'),
          _detailLine('Abertura', dateLabel(order.openedAt)),
          const Divider(height: 24),
          Text('Defeito relatado', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4), Text(order.reportedDefect),
          if (order.technicalReport.isNotEmpty) ...[const SizedBox(height: 12), Text('Laudo técnico', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(order.technicalReport)],
          const SizedBox(height: 14),
          Row(children: [Expanded(child: Text('Peças e componentes', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))), TextButton.icon(onPressed: order.status == OrderStatus.completedDelivered || order.status == OrderStatus.canceled ? null : () => _showAddPartDialog(context, orderId, () => setDialogState(() {})), icon: const Icon(Icons.add, size: 18), label: const Text('Adicionar'))]),
          if (order.items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Nenhuma peça adicionada.'))
          else ...order.items.map((item) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [const Icon(Icons.settings_outlined, size: 18), const SizedBox(width: 8), Expanded(child: Text('${item.partName} × ${item.quantity}')), Text(money(item.subtotal), style: const TextStyle(fontWeight: FontWeight.w700))]))),
          const Divider(height: 24),
          _detailLine('Subtotal de peças', money(order.partsSubtotal)),
          _detailLine('Subtotal de mão de obra', money(order.laborSubtotal)),
          _detailLine('Total da OS', money(order.total), bold: true),
          _detailLine('Total aprovado', order.approvedTotal == null ? 'Ainda não aprovado' : money(order.approvedTotal!), subdued: order.approvedTotal == null),
          _detailLine('Pago', money(order.paidAmount)),
          _detailLine('Saldo pendente', money(order.pendingAmount), bold: order.pendingAmount > 0),
          const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)), child: Text(order.quoteApproved ? 'Orçamento registrado como aprovado.' : 'Atenção: o orçamento ainda não foi aprovado.', style: TextStyle(color: order.quoteApproved ? const Color(0xFF166534) : const Color(0xFF9A3412), fontWeight: FontWeight.w700))),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(onPressed: () => _editTechnicalReport(context, orderId, order.technicalReport, () => setDialogState(() {})), icon: const Icon(Icons.description_outlined), label: const Text('Editar laudo')),
            if (order.status == OrderStatus.awaitingApproval && !order.quoteApproved) OutlinedButton.icon(onPressed: () => _editLaborDialog(context, orderId, order.laborSubtotal, () => setDialogState(() {})), icon: const Icon(Icons.attach_money), label: const Text('Definir mão de obra')),
            OutlinedButton.icon(onPressed: () => showDialog<void>(context: context, builder: (_) => OrderChatDialog(store: store, orderId: orderId, senderName: 'Oficina', senderRole: 'staff')), icon: const Icon(Icons.forum_outlined), label: Text('Chat (${store.messagesForOrder(orderId).length})')),
            OutlinedButton.icon(onPressed: order.status == OrderStatus.completedDelivered || order.status == OrderStatus.canceled ? null : () => _showPaymentDialog(context, orderId, order.pendingAmount, () => setDialogState(() {})), icon: const Icon(Icons.payments_outlined), label: const Text('Registrar pagamento')),
          ]),
          const SizedBox(height: 8),
          if (order.status == OrderStatus.awaitingApproval)
            Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFFFEDD5), borderRadius: BorderRadius.circular(10)), child: Text(order.total <= 0.009 ? 'Solicitação recebida. Avalie o veículo, registre o diagnóstico e monte o orçamento para o cliente.' : 'Orçamento enviado. A aprovação deve ser feita na área do cliente, usando a conta de demonstração.', style: const TextStyle(color: Color(0xFF9A3412), fontWeight: FontWeight.w700))),
          if (order.status == OrderStatus.inProgress)
            SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => _perform(context, () => store.setWaitingForParts(orderId), () => setDialogState(() {})), icon: const Icon(Icons.hourglass_empty), label: const Text('Marcar aguardando peças'))),
          if (order.status == OrderStatus.inProgress || order.status == OrderStatus.waitingForParts)
            SizedBox(width: double.infinity, child: FilledButton.tonalIcon(onPressed: () => _perform(context, () => store.markReadyForDelivery(orderId), () => setDialogState(() {})), icon: const Icon(Icons.done_all), label: const Text('Marcar pronta para entrega'))),
          if (order.status == OrderStatus.readyForDelivery)
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: order.pendingAmount <= 0.009 && order.quoteApproved && !order.hasUnapprovedItems ? () => _perform(context, () => store.completeAndDeliver(orderId), () => setDialogState(() {})) : null, icon: const Icon(Icons.task_alt), label: const Text('Concluir e registrar entrega'))),
        ]))),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Fechar'))],
      );
    })));
  }

  Future<void> _perform(BuildContext context, Future<void> Function() action, VoidCallback refresh) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      refresh();
      messenger.showSnackBar(const SnackBar(content: Text('Alteração registrada.')));
    } on StateError catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  Future<void> _showAddPartDialog(BuildContext context, String orderId, VoidCallback refresh) async {
    final availableParts = store.parts.where((part) => part.stock > 0).toList();
    if (availableParts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não há peças disponíveis em estoque.')));
      return;
    }
    String? partId = availableParts.first.id;
    final quantity = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setState) => AlertDialog(
      title: const Text('Adicionar peça à OS'),
      content: SizedBox(width: 420, child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: partId, isExpanded: true, decoration: const InputDecoration(labelText: 'Peça disponível', border: OutlineInputBorder()), items: availableParts.map((part) => DropdownMenuItem(value: part.id, child: Text('${part.name} • ${part.stock} un. • ${money(part.salePrice)}', overflow: TextOverflow.ellipsis))).toList(), onChanged: (value) => setState(() => partId = value)),
        const SizedBox(height: 12),
        TextFormField(controller: quantity, decoration: const InputDecoration(labelText: 'Quantidade', border: OutlineInputBorder()), keyboardType: TextInputType.number, validator: (value) { final parsed = int.tryParse(value ?? ''); if (parsed == null || parsed <= 0) return 'Informe uma quantidade maior que zero'; final selected = availableParts.firstWhere((part) => part.id == partId); if (parsed > selected.stock) return 'Estoque insuficiente (disponível: ${selected.stock})'; return null; }),
        const SizedBox(height: 8),
        const Text('Nesta versão demonstrativa, o estoque é debitado ao incluir a peça na ordem de serviço.'),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          await store.addPartToOrder(orderId: orderId, partId: partId!, quantity: int.parse(quantity.text));
          Navigator.pop(dialogContext);
          refresh();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Peça adicionada e estoque atualizado.')));
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        }
      }, child: const Text('Adicionar'))],
    )));
    quantity.dispose();
  }

  Future<void> _showPaymentDialog(BuildContext context, String orderId, double pending, VoidCallback refresh) async {
    if (pending <= 0.009) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Esta OS não possui saldo pendente.')));
      return;
    }
    final amount = TextEditingController(text: pending.toStringAsFixed(2).replaceAll('.', ','));
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Registrar pagamento'),
      content: SizedBox(width: 360, child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Saldo pendente: ${money(pending)}'), const SizedBox(height: 12), TextFormField(controller: amount, decoration: const InputDecoration(labelText: 'Valor recebido (RS)', border: OutlineInputBorder()), keyboardType: const TextInputType.numberWithOptions(decimal: true), validator: (value) { final parsed = _parseOptional(value ?? ''); if (parsed == null || parsed <= 0) return 'Informe um valor válido'; if (parsed > pending + 0.001) return 'Não pode ultrapassar o saldo pendente'; return null; })]))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          await store.recordPayment(orderId, _parseOptional(amount.text)!);
          Navigator.pop(dialogContext);
          refresh();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pagamento registrado.')));
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        }
      }, child: const Text('Salvar pagamento'))],
    ));
    amount.dispose();
  }

  Future<void> _editLaborDialog(BuildContext context, String orderId, double initial, VoidCallback refresh) async {
    final amount = TextEditingController(text: initial.toStringAsFixed(2).replaceAll('.', ','));
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Definir mão de obra'),
      content: SizedBox(width: 360, child: Form(key: formKey, child: TextFormField(
        controller: amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Valor da mão de obra (RS)', border: OutlineInputBorder()),
        validator: (value) { final parsed = _parseOptional(value ?? ''); return parsed == null || parsed < 0 ? 'Informe um valor válido.' : null; },
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
        FilledButton(onPressed: () async {
          if (!formKey.currentState!.validate()) return;
          try {
            await store.setLaborSubtotal(orderId, _parseOptional(amount.text)!);
            Navigator.pop(dialogContext);
            refresh();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Valor da mão de obra atualizado.')));
          } on StateError catch (error) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
          }
        }, child: const Text('Salvar')),
      ],
    ));
    amount.dispose();
  }

  Future<void> _editTechnicalReport(BuildContext context, String orderId, String initial, VoidCallback refresh) async {
    final report = TextEditingController(text: initial);
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Laudo técnico'),
      content: SizedBox(width: 460, child: TextField(controller: report, maxLines: 5, decoration: const InputDecoration(labelText: 'Diagnóstico e observações', alignLabelWithHint: true, border: OutlineInputBorder()))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        try {
          await store.setTechnicalReport(orderId, report.text);
          Navigator.pop(dialogContext);
          refresh();
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        }
      }, child: const Text('Salvar'))],
    ));
    report.dispose();
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.store, required this.onOpen});
  final ServiceOrder order;
  final AppStore store;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vehicle = store.vehicleForOrder(order);
    final client = vehicle == null ? null : store.clientForVehicle(vehicle);
    return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: theme.colorScheme.outlineVariant)), child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onOpen, child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      Row(children: [CircleAvatar(backgroundColor: theme.colorScheme.primaryContainer, child: Icon(Icons.car_repair, color: theme.colorScheme.primary)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${order.protocol} • ${vehicle?.plate ?? 'Sem placa'}', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text('${client?.name ?? 'Cliente não identificado'} • ${vehicle?.displayName ?? 'Veículo não identificado'}', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))])), _StatusChip(status: order.status, label: order.total <= 0.009 && order.status == OrderStatus.awaitingApproval ? 'Solicitação recebida' : null)]),
      const SizedBox(height: 12),
      Align(alignment: Alignment.centerLeft, child: Text(order.reportedDefect, maxLines: 2, overflow: TextOverflow.ellipsis)),
      const SizedBox(height: 12),
      Row(children: [Expanded(child: Text('Abertura: ${dateLabel(order.openedAt)}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))), Text('Total ${money(order.total)}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(width: 12), const Icon(Icons.chevron_right)]),
      if (order.pendingAmount > 0.009 && order.quoteApproved) Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft, child: Text('Pendente: ${money(order.pendingAmount)}', style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700, fontSize: 12)))),
    ]))));
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, this.label});
  final OrderStatus status;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (status) {
      OrderStatus.awaitingApproval => (const Color(0xFFFFEDD5), const Color(0xFF9A3412)),
      OrderStatus.inProgress => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      OrderStatus.waitingForParts => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      OrderStatus.readyForDelivery => (const Color(0xFFD1FAE5), const Color(0xFF065F46)),
      OrderStatus.completedDelivered => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      OrderStatus.canceled => (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
    };
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(18)), child: Text(label ?? status.label, style: TextStyle(color: foreground, fontWeight: FontWeight.w800, fontSize: 11)));
  }
}

Widget _detailLine(String label, String value, {bool bold = false, bool subdued = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(label, style: TextStyle(color: subdued ? const Color(0xFF9A3412) : null))), const SizedBox(width: 12), Flexible(child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: subdued ? const Color(0xFF9A3412) : null)))]));
double? _parseOptional(String value) => double.tryParse(value.trim().replaceAll(',', '.'));
