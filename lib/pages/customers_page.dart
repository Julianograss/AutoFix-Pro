import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../models/client.dart';
import '../models/vehicle.dart';

class CustomersPage extends StatelessWidget {
  const CustomersPage({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Clientes e veículos', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text('Mantenha os proprietários e os veículos organizados em um só lugar.', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant))])),
          const SizedBox(width: 10),
          FilledButton.icon(onPressed: () => _addClient(context), icon: const Icon(Icons.person_add_alt_1), label: const Text('Novo cliente')),
          const SizedBox(width: 8),
          OutlinedButton.icon(onPressed: store.clients.isEmpty ? null : () => _addVehicle(context), icon: const Icon(Icons.directions_car_filled_outlined), label: const Text('Novo veículo')),
        ]),
        const SizedBox(height: 18),
        Row(children: [_summary(context, Icons.people_alt_outlined, '${store.clients.length}', 'Clientes'), const SizedBox(width: 12), _summary(context, Icons.directions_car_outlined, '${store.vehicles.length}', 'Veículos')]),
        const SizedBox(height: 18),
        if (store.clients.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('Nenhum cliente cadastrado.')))
        else ...store.clients.map((client) => _ClientCard(client: client, vehicles: store.vehicles.where((vehicle) => vehicle.clientId == client.id).toList())),
      ]),
    );
  }

  Widget _summary(BuildContext context, IconData icon, String value, String label) {
    final theme = Theme.of(context);
    return Expanded(child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: theme.colorScheme.surface, border: Border.all(color: theme.colorScheme.outlineVariant), borderRadius: BorderRadius.circular(14)), child: Row(children: [Icon(icon, color: theme.colorScheme.primary), const SizedBox(width: 12), Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(width: 8), Text(label, style: theme.textTheme.bodyMedium)])));
  }

  Future<void> _addClient(BuildContext context) async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final cpf = TextEditingController();
    final address = TextEditingController();
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Cadastrar cliente'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        _textField(name, 'Nome completo', required: true), const SizedBox(height: 10),
        _textField(phone, 'Telefone', required: true), const SizedBox(height: 10),
        _textField(email, 'E-mail'), const SizedBox(height: 10),
        _textField(cpf, 'CPF'), const SizedBox(height: 10),
        _textField(address, 'Endereço'),
      ])))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          await store.addClient(name: name.text, phone: phone.text, email: email.text, cpf: cpf.text, address: address.text);
          Navigator.pop(dialogContext);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente cadastrado com sucesso.')));
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        }
      }, child: const Text('Salvar'))],
    ));
    name.dispose(); phone.dispose(); email.dispose(); cpf.dispose(); address.dispose();
  }

  Future<void> _addVehicle(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    String? clientId = store.clients.first.id;
    final plate = TextEditingController();
    final brand = TextEditingController();
    final model = TextEditingController();
    final year = TextEditingController(text: DateTime.now().year.toString());
    final km = TextEditingController(text: '0');
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setState) => AlertDialog(
      title: const Text('Cadastrar veículo'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: clientId, decoration: const InputDecoration(labelText: 'Cliente responsável', border: OutlineInputBorder()), items: store.clients.map((client) => DropdownMenuItem(value: client.id, child: Text(client.name, overflow: TextOverflow.ellipsis))).toList(), onChanged: (value) => setState(() => clientId = value)),
        const SizedBox(height: 10), _textField(plate, 'Placa', required: true), const SizedBox(height: 10),
        Row(children: [Expanded(child: _textField(brand, 'Marca', required: true)), const SizedBox(width: 10), Expanded(child: _textField(model, 'Modelo', required: true))]),
        const SizedBox(height: 10), Row(children: [Expanded(child: _textField(year, 'Ano', required: true, number: true, integer: true)), const SizedBox(width: 10), Expanded(child: _textField(km, 'Quilometragem', required: true, number: true, integer: true))]),
      ])))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          await store.addVehicle(clientId: clientId!, plate: plate.text, brand: brand.text, model: model.text, year: int.parse(year.text), kilometers: int.parse(km.text));
          Navigator.pop(dialogContext);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Veículo cadastrado com sucesso.')));
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        } on FormatException {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ano e quilometragem devem ser números inteiros.')));
        }
      }, child: const Text('Salvar'))],
    )));
    plate.dispose(); brand.dispose(); model.dispose(); year.dispose(); km.dispose();
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.client, required this.vehicles});
  final Client client;
  final List<Vehicle> vehicles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: theme.colorScheme.outlineVariant)), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [CircleAvatar(backgroundColor: theme.colorScheme.primaryContainer, child: Icon(Icons.person_outline, color: theme.colorScheme.primary)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(client.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text('${client.phone}${client.email.isEmpty ? '' : ' • ${client.email}'}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))])), Chip(label: Text('${vehicles.length} veículo(s)'))]),
      if (client.address.isNotEmpty || client.cpf.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 52, top: 7), child: Text([if (client.address.isNotEmpty) client.address, if (client.cpf.isNotEmpty) 'CPF: ${client.cpf}'].join(' • '), style: theme.textTheme.bodySmall)),
      if (vehicles.isNotEmpty) ...[
        const Divider(height: 22),
        ...vehicles.map((vehicle) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [const Icon(Icons.directions_car_outlined, size: 20), const SizedBox(width: 9), Expanded(child: Text('${vehicle.displayName} • ${vehicle.plate}', style: const TextStyle(fontWeight: FontWeight.w600))), Text('${vehicle.kilometers} km', style: theme.textTheme.bodySmall)]))),
      ],
    ])));
  }
}

Widget _textField(TextEditingController controller, String label, {bool required = false, bool number = false, bool integer = false}) => TextFormField(
  controller: controller,
  decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
  keyboardType: number ? TextInputType.number : TextInputType.text,
  validator: (value) {
    if (required && (value == null || value.trim().isEmpty)) return 'Campo obrigatório';
    if (number && value != null && value.trim().isNotEmpty) {
      final parsed = integer ? int.tryParse(value) : double.tryParse(value);
      if (parsed == null || parsed < 0) return 'Número inválido';
    }
    return null;
  },
);
