import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/client.dart';
import '../models/order_activity.dart';
import '../models/part.dart';
import '../models/service_order.dart';
import '../models/vehicle.dart';
import 'app_store.dart';

typedef _Rows = List<Map<String, dynamic>>;

/// Versão do [AppStore] ligada ao Supabase.
/// As leituras usam o mesmo cache em memória que as telas já consomem;
/// cada alteração é gravada no banco e, em seguida, os dados são recarregados.
/// As regras de negócio (estoque, aprovação, pagamentos) são aplicadas pelos
/// gatilhos do banco; as mensagens de erro deles chegam ao usuário como [StateError].
class SupabaseAppStore extends AppStore {
  SupabaseAppStore(this._db) : super(seedDemoData: false);

  final SupabaseClient _db;
  RealtimeChannel? _channel;
  Timer? _debounce;
  bool _disposed = false;

  String? get _uid => _db.auth.currentUser?.id;

  // ---------------------------------------------------------------- leitura

  Future<_Rows> _rows(PostgrestTransformBuilder<PostgrestList> query) async => _Rows.from(await query);

  @override
  Future<void> load() async {
    try {
      final results = await Future.wait([
        _rows(_db.from('clients').select().order('name')),
        _rows(_db.from('vehicles').select().order('plate')),
        _rows(_db.from('parts').select().eq('is_active', true).order('name')),
        _rows(_db.from('service_orders').select('*, service_order_items(*)').order('opened_at', ascending: false)),
        _rows(_db.from('payments').select('service_order_id, amount')),
        _rows(_db.from('order_messages').select().order('sent_at')),
        _rows(_db.from('order_updates').select().order('created_at')),
      ]);
      if (_disposed) return;

      final paid = <String, double>{};
      for (final row in results[4]) {
        final id = row['service_order_id'] as String;
        paid[id] = (paid[id] ?? 0) + (row['amount'] as num).toDouble();
      }

      final orders = results[3].map((row) {
        final id = row['id'] as String;
        final order = ServiceOrder(
          id: id,
          protocol: row['protocol'] as String,
          vehicleId: row['vehicle_id'] as String,
          reportedDefect: row['reported_defect'] as String,
          openedAt: DateTime.parse(row['opened_at'] as String).toLocal(),
          laborSubtotal: (row['labor_subtotal'] as num).toDouble(),
          status: _statusFromLabel(row['status'] as String),
          technicalReport: (row['technical_report'] as String?) ?? '',
          approvedTotal: (row['approved_total'] as num?)?.toDouble(),
          paidAmount: paid[id] ?? 0,
          quoteApproved: row['quote_approved_at'] != null,
          quoteDeclined: row['quote_declined'] == true,
          quoteDeclineReason: (row['quote_decline_reason'] as String?) ?? '',
        );
        final items = List<Map<String, dynamic>>.from((row['service_order_items'] as List?) ?? const [])
          ..sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
        for (final item in items) {
          order.items.add(OrderItem(
            partId: item['part_id'] as String,
            partName: item['part_name_snapshot'] as String,
            quantity: (item['quantity'] as num).toInt(),
            unitPrice: (item['unit_price'] as num).toDouble(),
            approved: item['approved'] == true,
          ));
        }
        return order;
      }).toList();

      final messages = <String, List<OrderMessage>>{};
      for (final row in results[5]) {
        final orderId = row['service_order_id'] as String;
        messages.putIfAbsent(orderId, () => []).add(OrderMessage(
              id: row['id'] as String,
              serviceOrderId: orderId,
              senderName: row['sender_name'] as String,
              senderRole: row['sender_role'] as String,
              message: row['message'] as String,
              sentAt: DateTime.parse(row['sent_at'] as String).toLocal(),
            ));
      }

      final updates = <String, List<OrderUpdate>>{};
      for (final row in results[6]) {
        final orderId = row['service_order_id'] as String;
        updates.putIfAbsent(orderId, () => []).add(OrderUpdate(
              id: row['id'] as String,
              serviceOrderId: orderId,
              title: row['title'] as String,
              description: (row['description'] as String?) ?? '',
              actor: (row['actor'] as String?) ?? 'Sistema',
              createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
            ));
      }

      replaceData(
        clients: results[0]
            .map((row) => Client(
                  id: row['id'] as String,
                  name: row['name'] as String,
                  phone: row['phone'] as String,
                  email: (row['email'] as String?) ?? '',
                  cpf: (row['cpf'] as String?) ?? '',
                  address: (row['address'] as String?) ?? '',
                ))
            .toList(),
        vehicles: results[1]
            .map((row) => Vehicle(
                  id: row['id'] as String,
                  clientId: row['client_id'] as String,
                  plate: row['plate'] as String,
                  brand: row['brand'] as String,
                  model: row['model'] as String,
                  year: (row['vehicle_year'] as num).toInt(),
                  kilometers: (row['kilometers'] as num).toInt(),
                ))
            .toList(),
        parts: results[2]
            .map((row) => Part(
                  id: row['id'] as String,
                  name: row['name'] as String,
                  sku: row['sku'] as String,
                  costPrice: (row['cost_price'] as num).toDouble(),
                  salePrice: (row['sale_price'] as num).toDouble(),
                  stock: (row['stock_quantity'] as num).toInt(),
                  minimumStock: (row['minimum_stock'] as num).toInt(),
                ))
            .toList(),
        orders: orders,
        messages: messages,
        updates: updates,
      );
    } on PostgrestException catch (error) {
      throw StateError(_friendly(error));
    } on StateError {
      rethrow;
    } catch (error) {
      debugPrint('Falha ao carregar dados: $error');
      throw StateError('Não foi possível carregar os dados. Verifique sua conexão.');
    }
  }

  OrderStatus _statusFromLabel(String label) =>
      OrderStatus.values.firstWhere((status) => status.label == label, orElse: () => OrderStatus.awaitingApproval);

  // ------------------------------------------------------------ tempo real

  void _closeChannel() {
    _debounce?.cancel();
    final channel = _channel;
    _channel = null;
    if (channel != null) _db.removeChannel(channel);
  }

  @override
  void startRealtime() {
    _closeChannel();
    var channel = _db.channel('autofix-changes');
    for (final table in const ['order_messages', 'order_updates', 'service_orders']) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => _scheduleReload(),
      );
    }
    channel.subscribe();
    _channel = channel;
  }

  void _scheduleReload() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (_disposed) return;
      try {
        await load();
      } catch (error) {
        debugPrint('Falha ao atualizar em tempo real: $error');
      }
    });
  }

  @override
  void stopRealtime() {
    _closeChannel();
    if (!_disposed) {
      replaceData(clients: [], vehicles: [], parts: [], orders: [], messages: {}, updates: {});
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _closeChannel();
    super.dispose();
  }

  // ----------------------------------------------------------------- erros

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (error) {
      throw StateError(_friendly(error));
    } on AuthException catch (error) {
      throw StateError(error.message);
    } on StateError {
      rethrow;
    } catch (error) {
      debugPrint('Erro na operação: $error');
      throw StateError('Não foi possível concluir a operação. Verifique sua conexão e tente novamente.');
    }
  }

  String _friendly(PostgrestException error) {
    final text = '${error.message} ${error.details}'.toLowerCase();
    if (error.code == '23505') {
      if (text.contains('plate')) return 'Já existe um veículo cadastrado com essa placa.';
      if (text.contains('sku')) return 'Já existe uma peça com esse SKU.';
      return 'Já existe um registro com esses dados.';
    }
    if (error.code == '42501' || text.contains('row-level security') || text.contains('permission denied')) {
      return 'Você não tem permissão para realizar esta ação.';
    }
    return error.message;
  }

  String? _nullIfEmpty(String value) => value.trim().isEmpty ? null : value.trim();

  /// Registra o andamento da OS. Uma falha aqui não desfaz a operação principal.
  Future<void> _log(String orderId, String title, String description, [String actor = 'Oficina']) async {
    try {
      await _db.from('order_updates').insert({'service_order_id': orderId, 'title': title, 'description': description, 'actor': actor});
    } catch (error) {
      debugPrint('Falha ao registrar andamento: $error');
    }
  }

  // ------------------------------------------------------------- cadastros

  @override
  Future<void> addClient({required String name, required String phone, String email = '', String cpf = '', String address = ''}) async {
    if (name.trim().isEmpty || phone.trim().isEmpty) throw StateError('Informe o nome e o telefone do cliente.');
    await _run(() async {
      await _db.from('clients').insert({
        'name': name.trim(),
        'phone': phone.trim(),
        'email': _nullIfEmpty(email),
        'cpf': _nullIfEmpty(cpf),
        'address': _nullIfEmpty(address),
      });
    });
    await load();
  }

  @override
  Future<void> addVehicle({required String clientId, required String plate, required String brand, required String model, required int year, required int kilometers}) async {
    if (plate.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').isEmpty || brand.trim().isEmpty || model.trim().isEmpty) {
      throw StateError('Preencha placa, marca e modelo.');
    }
    await _run(() async {
      await _db.from('vehicles').insert({
        'client_id': clientId,
        'plate': plate,
        'brand': brand.trim(),
        'model': model.trim(),
        'vehicle_year': year,
        'kilometers': kilometers,
      });
    });
    await load();
  }

  @override
  Future<void> addPart({required String name, required String sku, required double costPrice, required double salePrice, required int stock, required int minimumStock}) async {
    if (name.trim().isEmpty || sku.trim().isEmpty) throw StateError('Informe o nome e o SKU da peça.');
    if (costPrice < 0 || salePrice < 0 || stock < 0 || minimumStock < 0) throw StateError('Os valores e quantidades não podem ser negativos.');
    await _run(() async {
      await _db.from('parts').insert({
        'name': name.trim(),
        'sku': sku,
        'cost_price': costPrice,
        'sale_price': salePrice,
        'stock_quantity': stock,
        'minimum_stock': minimumStock,
      });
    });
    await load();
  }

  @override
  Future<void> adjustStock(String partId, int delta) async {
    await _run(() async {
      await _db.rpc('adjust_part_stock', params: {'p_part_id': partId, 'p_delta': delta});
    });
    await load();
  }

  // ------------------------------------------------------ ordens de serviço

  @override
  Future<ServiceOrder> createOrder({required String vehicleId, required String reportedDefect, required double laborSubtotal}) async {
    if (reportedDefect.trim().isEmpty) throw StateError('Informe o defeito relatado.');
    if (laborSubtotal < 0) throw StateError('O valor da mão de obra não pode ser negativo.');
    final id = await _run(() async {
      final row = await _db.from('service_orders').insert({
        'vehicle_id': vehicleId,
        'reported_defect': reportedDefect.trim(),
        'labor_subtotal': laborSubtotal,
        'created_by': _uid,
      }).select('id').single();
      return row['id'] as String;
    });
    await _log(id, 'Ordem criada', 'A oficina registrou a ordem de serviço.');
    await load();
    return orders.firstWhere((order) => order.id == id);
  }

  @override
  Future<ServiceOrder> createClientRequest({required String clientId, required String vehicleId, required String reportedDefect}) async {
    if (reportedDefect.trim().isEmpty) throw StateError('Informe o defeito relatado.');
    final id = await _run(() async {
      final result = await _db.rpc('client_create_request', params: {'p_vehicle_id': vehicleId, 'p_defect': reportedDefect.trim()});
      return result as String;
    });
    await load();
    return orders.firstWhere((order) => order.id == id);
  }

  @override
  Future<void> addPartToOrder({required String orderId, required String partId, required int quantity}) async {
    if (quantity <= 0) throw StateError('A quantidade deve ser maior que zero.');
    final part = parts.firstWhere((item) => item.id == partId, orElse: () => throw StateError('Peça não encontrada.'));
    await _run(() async {
      // Nome e preço são sobrescritos pelo gatilho do banco com os valores atuais da peça.
      await _db.from('service_order_items').insert({
        'service_order_id': orderId,
        'part_id': partId,
        'quantity': quantity,
        'part_name_snapshot': part.name,
        'unit_price': part.salePrice,
      });
    });
    await _log(orderId, 'Peça adicionada ao orçamento', '${part.name} • $quantity unidade(s) adicionada(s) à proposta.');
    await load();
  }

  @override
  Future<void> approveQuoteAndStart(String orderId) async {
    await _run(() async {
      await _db.rpc('client_approve_quote', params: {'p_order_id': orderId});
    });
    await load();
  }

  @override
  Future<void> declineQuote(String orderId, String reason) async {
    if (reason.trim().isEmpty) throw StateError('Informe o motivo da recusa ou converse com a oficina.');
    await _run(() async {
      await _db.rpc('client_decline_quote', params: {'p_order_id': orderId, 'p_reason': reason.trim()});
    });
    await load();
  }

  @override
  Future<void> setTechnicalReport(String orderId, String report) async {
    await _run(() async {
      await _db.from('service_orders').update({'technical_report': report.trim()}).eq('id', orderId);
    });
    await _log(orderId, 'Diagnóstico atualizado', report.trim().isEmpty ? 'O laudo técnico foi atualizado.' : report.trim());
    await load();
  }

  @override
  Future<void> setLaborSubtotal(String orderId, double amount) async {
    if (amount < 0) throw StateError('A mão de obra não pode ter valor negativo.');
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.quoteApproved || order.status != OrderStatus.awaitingApproval) {
      throw StateError('A mão de obra só pode ser alterada antes da aprovação do orçamento.');
    }
    await _run(() async {
      await _db.from('service_orders').update({'labor_subtotal': amount}).eq('id', orderId);
    });
    await load();
    final updated = orders.firstWhere((item) => item.id == orderId);
    await _log(orderId, 'Orçamento atualizado', 'Mão de obra definida em ${money(amount)}. Total atual: ${money(updated.total)}.');
    await load();
  }

  Future<void> _changeStatus(String orderId, OrderStatus status, String title, String description) async {
    await _run(() async {
      await _db.from('service_orders').update({'status': status.label}).eq('id', orderId);
    });
    await _log(orderId, title, description);
    await load();
  }

  @override
  Future<void> setWaitingForParts(String orderId) =>
      _changeStatus(orderId, OrderStatus.waitingForParts, 'Aguardando peças', 'A execução foi pausada enquanto a oficina aguarda peças.');

  @override
  Future<void> markReadyForDelivery(String orderId) =>
      _changeStatus(orderId, OrderStatus.readyForDelivery, 'Pronta para entrega', 'O serviço foi finalizado e o veículo está pronto para retirada.');

  @override
  Future<void> completeAndDeliver(String orderId) =>
      _changeStatus(orderId, OrderStatus.completedDelivered, 'Veículo entregue', 'A ordem de serviço foi concluída e o veículo foi entregue.');

  @override
  Future<void> recordPayment(String orderId, double amount) async {
    if (amount <= 0) throw StateError('Informe um valor de pagamento maior que zero.');
    await _run(() async {
      await _db.from('payments').insert({'service_order_id': orderId, 'amount': amount, 'payment_method': 'Outro'});
    });
    await _log(orderId, 'Pagamento registrado', 'Pagamento de ${money(amount)} registrado pela oficina.');
    await load();
  }

  // ------------------------------------------------------------------ chat

  @override
  Future<void> sendMessage({required String orderId, required String senderName, required String senderRole, required String message}) async {
    if (message.trim().isEmpty) throw StateError('Digite uma mensagem.');
    await _run(() async {
      await _db.from('order_messages').insert({
        'service_order_id': orderId,
        'sender_id': _uid,
        'sender_name': senderName.trim(),
        'sender_role': senderRole,
        'message': message.trim(),
      });
    });
    await load();
  }
}
