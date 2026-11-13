import 'package:flutter/material.dart';

import '../data/app_store.dart';
import '../models/part.dart';

class PartsPage extends StatelessWidget {
  const PartsPage({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sortedParts = [...store.parts]..sort((a, b) => a.name.compareTo(b.name));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Peças e estoque', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text('Cadastre peças, consulte preços e acompanhe o saldo disponível.', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant))]),),
          const SizedBox(width: 12), FilledButton.icon(onPressed: () => _showAddPartDialog(context), icon: const Icon(Icons.add), label: const Text('Nova peça')),
        ]),
        const SizedBox(height: 18),
        Card(elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: theme.colorScheme.outlineVariant)), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [const Icon(Icons.inventory_2_outlined), const SizedBox(width: 12), Expanded(child: Text('${store.parts.length} peças cadastradas')), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: store.lowStockCount > 0 ? const Color(0xFFFFEDD5) : const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)), child: Text('${store.lowStockCount} em alerta', style: TextStyle(color: store.lowStockCount > 0 ? const Color(0xFF9A3412) : const Color(0xFF166534), fontWeight: FontWeight.w700)))]))),
        const SizedBox(height: 16),
        if (sortedParts.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('Nenhuma peça cadastrada.')))
        else ...sortedParts.map((part) => _PartCard(part: part, onIncrease: () => _adjustStock(context, part, 1), onDecrease: () => _adjustStock(context, part, -1))),
        const SizedBox(height: 10),
        Text('Regra de negócio: a inclusão de uma peça em uma OS debita o estoque imediatamente. A operação é bloqueada quando a quantidade disponível é insuficiente.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ]),
    );
  }

  Future<void> _adjustStock(BuildContext context, Part part, int delta) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await store.adjustStock(part.id, delta);
      messenger.showSnackBar(SnackBar(content: Text(delta > 0 ? 'Estoque de ${part.name} atualizado.' : 'Uma unidade de ${part.name} foi retirada do estoque.')));
    } on StateError catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  Future<void> _showAddPartDialog(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final sku = TextEditingController();
    final cost = TextEditingController(text: '0');
    final price = TextEditingController(text: '0');
    final stock = TextEditingController(text: '0');
    final minimum = TextEditingController(text: '0');
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Cadastrar peça'),
      content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
        _field(name, 'Nome da peça'), const SizedBox(height: 10),
        _field(sku, 'Código SKU'), const SizedBox(height: 10),
        Row(children: [Expanded(child: _field(cost, 'Preço de custo', number: true)), const SizedBox(width: 10), Expanded(child: _field(price, 'Preço de venda', number: true))]),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: _field(stock, 'Estoque atual', number: true, integer: true)), const SizedBox(width: 10), Expanded(child: _field(minimum, 'Estoque mínimo', number: true, integer: true))]),
      ])))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')), FilledButton(onPressed: () async {
        if (!formKey.currentState!.validate()) return;
        try {
          await store.addPart(name: name.text, sku: sku.text, costPrice: _parseNumber(cost.text), salePrice: _parseNumber(price.text), stock: int.parse(stock.text), minimumStock: int.parse(minimum.text));
          Navigator.pop(dialogContext);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Peça cadastrada com sucesso.')));
        } on StateError catch (error) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
        } on FormatException {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verifique os campos numéricos.')));
        }
      }, child: const Text('Salvar'))],
    ));
    name.dispose(); sku.dispose(); cost.dispose(); price.dispose(); stock.dispose(); minimum.dispose();
  }

  Widget _field(TextEditingController controller, String label, {bool number = false, bool integer = false}) => TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
    keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
    validator: (value) {
      if (value == null || value.trim().isEmpty) return 'Obrigatório';
      if (number) {
        final parsed = integer ? int.tryParse(value) : _tryParseNumber(value);
        if (parsed == null || parsed < 0) return 'Número inválido';
      }
      return null;
    },
  );
}

class _PartCard extends StatelessWidget {
  const _PartCard({required this.part, required this.onIncrease, required this.onDecrease});
  final Part part;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final alert = part.isLowStock;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: alert ? const Color(0xFFF59E0B) : theme.colorScheme.outlineVariant)),
      child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        Container(width: 48, height: 48, decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.settings_outlined, color: theme.colorScheme.primary)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(part.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text('SKU: ${part.sku}  •  Custo: ${money(part.costPrice)}  •  Venda: ${money(part.salePrice)}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)), const SizedBox(height: 7), Text(alert ? 'Estoque baixo • mínimo: ${part.minimumStock}' : 'Estoque dentro do limite', style: TextStyle(color: alert ? const Color(0xFFB45309) : const Color(0xFF15803D), fontWeight: FontWeight.w600, fontSize: 12))])),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${part.stock}', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)), Text('unidades', style: theme.textTheme.bodySmall), const SizedBox(height: 4), Row(mainAxisSize: MainAxisSize.min, children: [IconButton(tooltip: 'Retirar uma unidade', onPressed: part.stock > 0 ? onDecrease : null, icon: const Icon(Icons.remove_circle_outline)), IconButton(tooltip: 'Adicionar uma unidade', onPressed: onIncrease, icon: const Icon(Icons.add_circle_outline))])]),
      ])),
    );
  }
}

double _parseNumber(String value) => double.parse(value.trim().replaceAll(',', '.'));
double? _tryParseNumber(String value) => double.tryParse(value.trim().replaceAll(',', '.'));
