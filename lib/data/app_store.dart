import 'package:flutter/foundation.dart';

import '../models/client.dart';
import '../models/order_activity.dart';
import '../models/part.dart';
import '../models/service_order.dart';
import '../models/vehicle.dart';

/// Estado da aplicação.
/// Esta classe é a implementação em memória (modo demonstração e testes).
/// Com o Supabase configurado, `SupabaseAppStore` a estende e grava no banco.
/// Todas as operações que alteram dados são assíncronas.
class AppStore extends ChangeNotifier {
  AppStore({bool seedDemoData = true}) {
    if (seedDemoData) _seedDemoData();
  }

  /// Carrega os dados do backend (sem efeito no modo em memória).
  Future<void> load() async {}

  /// Assina atualizações em tempo real (sem efeito no modo em memória).
  void startRealtime() {}

  /// Encerra as assinaturas e limpa os dados ao sair da conta.
  void stopRealtime() {}

  /// Usado pelas subclasses para trocar todo o conteúdo carregado.
  @protected
  void replaceData({
    required List<Client> clients,
    required List<Vehicle> vehicles,
    required List<Part> parts,
    required List<ServiceOrder> orders,
    required Map<String, List<OrderMessage>> messages,
    required Map<String, List<OrderUpdate>> updates,
  }) {
    this.clients..clear()..addAll(clients);
    this.vehicles..clear()..addAll(vehicles);
    this.parts..clear()..addAll(parts);
    this.orders..clear()..addAll(orders);
    _messages..clear()..addAll(messages);
    _updates..clear()..addAll(updates);
    notifyListeners();
  }

  final List<Client> clients = [];
  final List<Vehicle> vehicles = [];
  final List<Part> parts = [];
  final List<ServiceOrder> orders = [];
  final Map<String, List<OrderMessage>> _messages = {};
  final Map<String, List<OrderUpdate>> _updates = {};
  int _sequence = 100;

  void _seedDemoData() {
    clients.addAll([
      Client(id: 'c1', name: 'Mariana Costa', phone: '(54) 99912-3456', email: 'mariana@email.com', address: 'Centro'),
      Client(id: 'c2', name: 'Rafael Souza', phone: '(54) 99876-1122', email: 'rafael@email.com', address: 'Bairro Planalto'),
      Client(id: 'c3', name: 'Camila Martins', phone: '(54) 99123-7788', email: 'camila@email.com', address: 'São José'),
    ]);
    vehicles.addAll([
      Vehicle(id: 'v1', clientId: 'c1', plate: 'ABC1D23', brand: 'Chevrolet', model: 'Onix', year: 2022, kilometers: 42500),
      Vehicle(id: 'v2', clientId: 'c2', plate: 'DEF4G56', brand: 'Fiat', model: 'Argo', year: 2021, kilometers: 61800),
      Vehicle(id: 'v3', clientId: 'c3', plate: 'GHI7J89', brand: 'Volkswagen', model: 'Polo', year: 2023, kilometers: 28700),
    ]);
    parts.addAll([
      Part(id: 'p1', name: 'Filtro de óleo', sku: 'FLT-001', costPrice: 18, salePrice: 32, stock: 12, minimumStock: 4),
      Part(id: 'p2', name: 'Óleo 5W30 (1L)', sku: 'OL-530', costPrice: 28, salePrice: 45, stock: 18, minimumStock: 5),
      Part(id: 'p3', name: 'Pastilha de freio dianteira', sku: 'FRE-020', costPrice: 95, salePrice: 149.90, stock: 3, minimumStock: 4),
      Part(id: 'p4', name: 'Filtro de ar', sku: 'FLT-010', costPrice: 22, salePrice: 39.90, stock: 7, minimumStock: 3),
    ]);
    final order = ServiceOrder(
      id: 'os1',
      protocol: 'OS-2026-001',
      vehicleId: 'v1',
      reportedDefect: 'Revisão preventiva e troca de óleo',
      openedAt: DateTime.now().subtract(const Duration(days: 1)),
      laborSubtotal: 120,
      status: OrderStatus.awaitingApproval,
    );
    order.items.add(OrderItem(partId: 'p1', partName: 'Filtro de óleo', quantity: 1, unitPrice: 32));
    // A amostra demonstra o fluxo de OS; o estoque é ajustado para refletir a peça já reservada.
    parts.firstWhere((part) => part.id == 'p1').stock -= 1;
    orders.add(order);
    _addUpdate(order.id, 'Solicitação recebida', 'A oficina recebeu a solicitação e está analisando o atendimento.', 'Sistema');
    _addUpdate(order.id, 'Orçamento preparado', 'O orçamento demonstrativo está disponível para consulta do cliente.', 'Oficina');
    _appendMessage(
      orderId: order.id,
      senderName: 'AutoFix Pro',
      senderRole: 'staff',
      message: 'Olá, Mariana! Recebemos seu veículo. Você pode acompanhar esta ordem e conversar conosco por aqui.',
    );
    _appendMessage(
      orderId: order.id,
      senderName: 'Mariana Costa',
      senderRole: 'client',
      message: 'Olá! Gostaria de acompanhar o orçamento e o andamento do serviço.',
    );
  }

  String _newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}-${++_sequence}';
  String _newProtocol() => 'OS-${DateTime.now().year}-${(++_sequence).toString().padLeft(3, '0')}';

  List<OrderMessage> messagesForOrder(String orderId) => List.unmodifiable(_messages[orderId] ?? const []);

  List<OrderUpdate> updatesForOrder(String orderId) => List.unmodifiable(_updates[orderId] ?? const []);

  List<ServiceOrder> ordersForClient(String clientId) {
    final vehicleIds = vehicles.where((vehicle) => vehicle.clientId == clientId).map((vehicle) => vehicle.id).toSet();
    return orders.where((order) => vehicleIds.contains(order.vehicleId)).toList()
      ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
  }

  void _addUpdate(String orderId, String title, String description, String actor) {
    final updates = _updates.putIfAbsent(orderId, () => []);
    updates.add(OrderUpdate(
      id: _newId('upd'),
      serviceOrderId: orderId,
      title: title,
      description: description,
      actor: actor,
      createdAt: DateTime.now(),
    ));
    notifyListeners();
  }

  Future<void> sendMessage({
    required String orderId,
    required String senderName,
    required String senderRole,
    required String message,
  }) async {
    _appendMessage(orderId: orderId, senderName: senderName, senderRole: senderRole, message: message);
  }

  void _appendMessage({
    required String orderId,
    required String senderName,
    required String senderRole,
    required String message,
  }) {
    if (message.trim().isEmpty) throw StateError('Digite uma mensagem.');
    if (orders.every((order) => order.id != orderId)) throw StateError('Ordem de serviço não encontrada.');
    final messages = _messages.putIfAbsent(orderId, () => []);
    messages.add(OrderMessage(
      id: _newId('msg'),
      serviceOrderId: orderId,
      senderName: senderName.trim(),
      senderRole: senderRole,
      message: message.trim(),
      sentAt: DateTime.now(),
    ));
    notifyListeners();
  }

  Future<ServiceOrder> createClientRequest({required String clientId, required String vehicleId, required String reportedDefect}) async {
    final matchingVehicles = vehicles.where((item) => item.id == vehicleId && item.clientId == clientId);
    if (matchingVehicles.isEmpty) throw StateError('Selecione um veículo cadastrado na sua conta.');
    final order = await createOrder(vehicleId: vehicleId, reportedDefect: reportedDefect, laborSubtotal: 0);
    _addUpdate(order.id, 'Solicitação enviada', 'O cliente enviou uma solicitação e aguarda a avaliação da oficina.', 'Cliente');
    _appendMessage(orderId: order.id, senderName: 'Cliente', senderRole: 'client', message: 'Olá! Abri esta solicitação: ${reportedDefect.trim()}');
    return order;
  }

  Future<void> declineQuote(String orderId, String reason) async {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.status != OrderStatus.awaitingApproval) throw StateError('Esta ordem não está aguardando aprovação.');
    if (order.total <= 0) throw StateError('A oficina ainda não enviou um orçamento com valor.');
    if (reason.trim().isEmpty) throw StateError('Informe o motivo da recusa ou converse com a oficina.');
    order.quoteDeclined = true;
    order.quoteDeclineReason = reason.trim();
    _addUpdate(order.id, 'Orçamento recusado', 'O cliente recusou o orçamento: ${reason.trim()}', 'Cliente');
    _appendMessage(orderId: order.id, senderName: 'Cliente', senderRole: 'client', message: 'Não aprovei o orçamento. Motivo: ${reason.trim()}');
    notifyListeners();
  }

  Client? clientForVehicle(Vehicle vehicle) {
    for (final client in clients) {
      if (client.id == vehicle.clientId) return client;
    }
    return null;
  }

  Vehicle? vehicleForOrder(ServiceOrder order) {
    for (final vehicle in vehicles) {
      if (vehicle.id == order.vehicleId) return vehicle;
    }
    return null;
  }

  Future<void> addClient({required String name, required String phone, String email = '', String cpf = '', String address = ''}) async {
    if (name.trim().isEmpty || phone.trim().isEmpty) {
      throw StateError('Informe o nome e o telefone do cliente.');
    }
    clients.add(Client(id: _newId('c'), name: name.trim(), phone: phone.trim(), email: email.trim(), cpf: cpf.trim(), address: address.trim()));
    notifyListeners();
  }

  Future<void> addVehicle({required String clientId, required String plate, required String brand, required String model, required int year, required int kilometers}) async {
    final normalizedPlate = plate.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (clients.every((client) => client.id != clientId)) throw StateError('Selecione um cliente válido.');
    if (normalizedPlate.isEmpty || brand.trim().isEmpty || model.trim().isEmpty) throw StateError('Preencha placa, marca e modelo.');
    if (vehicles.any((vehicle) => vehicle.plate.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase() == normalizedPlate)) {
      throw StateError('Já existe um veículo cadastrado com essa placa.');
    }
    vehicles.add(Vehicle(id: _newId('v'), clientId: clientId, plate: normalizedPlate, brand: brand.trim(), model: model.trim(), year: year, kilometers: kilometers));
    notifyListeners();
  }

  Future<void> addPart({required String name, required String sku, required double costPrice, required double salePrice, required int stock, required int minimumStock}) async {
    if (name.trim().isEmpty || sku.trim().isEmpty) throw StateError('Informe o nome e o SKU da peça.');
    if (costPrice < 0 || salePrice < 0 || stock < 0 || minimumStock < 0) throw StateError('Os valores e quantidades não podem ser negativos.');
    if (parts.any((part) => part.sku.toLowerCase() == sku.trim().toLowerCase())) throw StateError('Já existe uma peça com esse SKU.');
    parts.add(Part(id: _newId('p'), name: name.trim(), sku: sku.trim(), costPrice: costPrice, salePrice: salePrice, stock: stock, minimumStock: minimumStock));
    notifyListeners();
  }

  Future<void> adjustStock(String partId, int delta) async {
    final part = parts.firstWhere((item) => item.id == partId);
    if (part.stock + delta < 0) throw StateError('O estoque não pode ficar negativo.');
    part.stock += delta;
    notifyListeners();
  }

  Future<ServiceOrder> createOrder({required String vehicleId, required String reportedDefect, required double laborSubtotal}) async {
    if (vehicles.every((vehicle) => vehicle.id != vehicleId)) throw StateError('Selecione um veículo válido.');
    if (reportedDefect.trim().isEmpty) throw StateError('Informe o defeito relatado.');
    if (laborSubtotal < 0) throw StateError('O valor da mão de obra não pode ser negativo.');
    final order = ServiceOrder(
      id: _newId('os'),
      protocol: _newProtocol(),
      vehicleId: vehicleId,
      reportedDefect: reportedDefect.trim(),
      openedAt: DateTime.now(),
      laborSubtotal: laborSubtotal,
    );
    orders.insert(0, order);
    _addUpdate(order.id, 'Ordem criada', 'A oficina registrou a ordem de serviço.', 'Oficina');
    notifyListeners();
    return order;
  }

  /// Regra 1: a peça é debitada no momento em que é incluída na OS.
  /// Se não houver saldo suficiente, a operação é bloqueada e nada é alterado.
  Future<void> addPartToOrder({required String orderId, required String partId, required int quantity}) async {
    if (quantity <= 0) throw StateError('A quantidade deve ser maior que zero.');
    final order = orders.firstWhere((item) => item.id == orderId);
    if (![OrderStatus.awaitingApproval, OrderStatus.inProgress, OrderStatus.waitingForParts].contains(order.status)) {
      throw StateError('Não é possível alterar peças de uma OS pronta para entrega, concluída ou cancelada.');
    }
    final part = parts.firstWhere((item) => item.id == partId);
    if (part.stock < quantity) throw StateError('Estoque insuficiente. Disponível: ${part.stock}.');
    part.stock -= quantity;
    order.items.add(OrderItem(partId: part.id, partName: part.name, quantity: quantity, unitPrice: part.salePrice));
    // Ao mudar os itens, uma aprovação anterior perde validade e precisa ser refeita.
    order.quoteApproved = false;
    order.quoteDeclined = false;
    order.quoteDeclineReason = '';
    order.approvedTotal = null;
    if (order.status == OrderStatus.inProgress || order.status == OrderStatus.waitingForParts) {
      order.status = OrderStatus.awaitingApproval;
    }
    _addUpdate(order.id, 'Peça adicionada ao orçamento', '${part.name} • ${quantity} unidade(s) adicionada(s) à proposta.', 'Oficina');
    notifyListeners();
  }

  /// Regra 2: grava o total exato da OS e só então permite iniciar a execução.
  Future<void> approveQuoteAndStart(String orderId) async {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.status != OrderStatus.awaitingApproval) throw StateError('A OS não está aguardando aprovação.');
    if (order.total <= 0) throw StateError('A oficina ainda não enviou um orçamento com valor.');
    if (order.quoteDeclined) throw StateError('O orçamento foi recusado e precisa ser revisado pela oficina.');
    order.approvedTotal = order.total;
    order.quoteApproved = true;
    for (final item in order.items) {
      item.approved = true;
    }
    order.status = OrderStatus.inProgress;
    _addUpdate(order.id, 'Orçamento aprovado', 'O cliente aprovou o valor de ${money(order.total)} e o serviço pode começar.', 'Cliente');
    notifyListeners();
  }

  Future<void> setTechnicalReport(String orderId, String report) async {
    final order = orders.firstWhere((item) => item.id == orderId);
    order.technicalReport = report.trim();
    _addUpdate(order.id, 'Diagnóstico atualizado', report.trim().isEmpty ? 'O laudo técnico foi atualizado.' : report.trim(), 'Oficina');
    notifyListeners();
  }

  Future<void> setLaborSubtotal(String orderId, double amount) async {
    if (amount < 0) throw StateError('A mão de obra não pode ter valor negativo.');
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.quoteApproved || order.status != OrderStatus.awaitingApproval) {
      throw StateError('A mão de obra só pode ser alterada antes da aprovação do orçamento.');
    }
    order.laborSubtotal = amount;
    order.quoteDeclined = false;
    order.quoteDeclineReason = '';
    order.approvedTotal = null;
    _addUpdate(order.id, 'Orçamento atualizado', 'Mão de obra definida em ${money(amount)}. Total atual: ${money(order.total)}.', 'Oficina');
    notifyListeners();
  }

  Future<void> setWaitingForParts(String orderId) async {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.status != OrderStatus.inProgress) {
      throw StateError('Somente uma OS em execução pode aguardar peças.');
    }
    order.status = OrderStatus.waitingForParts;
    _addUpdate(order.id, 'Aguardando peças', 'A execução foi pausada enquanto a oficina aguarda peças.', 'Oficina');
    notifyListeners();
  }

  Future<void> markReadyForDelivery(String orderId) async {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (!order.quoteApproved || order.hasUnapprovedItems) throw StateError('A OS possui orçamento ou itens sem aprovação.');
    if (order.status != OrderStatus.inProgress && order.status != OrderStatus.waitingForParts) {
      throw StateError('A OS precisa estar em execução ou aguardando peças.');
    }
    order.status = OrderStatus.readyForDelivery;
    _addUpdate(order.id, 'Pronta para entrega', 'O serviço foi finalizado e o veículo está pronto para retirada.', 'Oficina');
    notifyListeners();
  }

  Future<void> recordPayment(String orderId, double amount) async {
    if (amount <= 0) throw StateError('Informe um valor de pagamento maior que zero.');
    final order = orders.firstWhere((item) => item.id == orderId);
    if (!order.quoteApproved) throw StateError('Aprove o orçamento antes de registrar o pagamento.');
    if (order.paidAmount + amount > order.total + 0.001) throw StateError('O pagamento não pode ultrapassar o total da OS.');
    order.paidAmount += amount;
    _addUpdate(order.id, 'Pagamento registrado', 'Pagamento de ${money(amount)} registrado pela oficina.', 'Oficina');
    notifyListeners();
  }

  /// Regra 3: não conclui se houver saldo pendente ou orçamento/itens não aprovados.
  Future<void> completeAndDeliver(String orderId) async {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (!order.quoteApproved || order.hasUnapprovedItems) throw StateError('Não é possível concluir: existe orçamento ou item sem aprovação.');
    if (order.pendingAmount > 0.009) throw StateError('Não é possível concluir: falta receber ${money(order.pendingAmount)}.');
    if (order.status != OrderStatus.readyForDelivery) throw StateError('Marque a OS como pronta para entrega antes de concluir.');
    order.status = OrderStatus.completedDelivered;
    _addUpdate(order.id, 'Veículo entregue', 'A ordem de serviço foi concluída e o veículo foi entregue.', 'Oficina');
    notifyListeners();
  }

  int get lowStockCount => parts.where((part) => part.isLowStock).length;
  int get openOrdersCount => orders.where((order) => ![OrderStatus.completedDelivered, OrderStatus.canceled].contains(order.status)).length;
  double get receivedAmount => orders.fold<double>(0, (sum, order) => sum + order.paidAmount);
}

String money(num value) => 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
String dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
