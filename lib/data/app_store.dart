import 'package:flutter/foundation.dart';

import '../models/client.dart';
import '../models/part.dart';
import '../models/service_order.dart';
import '../models/vehicle.dart';

/// Estado demonstrativo da aplicação.
/// Nesta primeira versão os dados existem em memória e são reiniciados ao fechar o app.
/// A estrutura está separada para facilitar a substituição por um repositório Supabase/API.
class AppStore extends ChangeNotifier {
  AppStore() {
    _seedDemoData();
  }

  final List<Client> clients = [];
  final List<Vehicle> vehicles = [];
  final List<Part> parts = [];
  final List<ServiceOrder> orders = [];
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
  }

  String _newId(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}-${++_sequence}';
  String _newProtocol() => 'OS-${DateTime.now().year}-${(++_sequence).toString().padLeft(3, '0')}';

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

  void addClient({required String name, required String phone, String email = '', String cpf = '', String address = ''}) {
    if (name.trim().isEmpty || phone.trim().isEmpty) {
      throw StateError('Informe o nome e o telefone do cliente.');
    }
    clients.add(Client(id: _newId('c'), name: name.trim(), phone: phone.trim(), email: email.trim(), cpf: cpf.trim(), address: address.trim()));
    notifyListeners();
  }

  void addVehicle({required String clientId, required String plate, required String brand, required String model, required int year, required int kilometers}) {
    final normalizedPlate = plate.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (clients.every((client) => client.id != clientId)) throw StateError('Selecione um cliente válido.');
    if (normalizedPlate.isEmpty || brand.trim().isEmpty || model.trim().isEmpty) throw StateError('Preencha placa, marca e modelo.');
    if (vehicles.any((vehicle) => vehicle.plate.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase() == normalizedPlate)) {
      throw StateError('Já existe um veículo cadastrado com essa placa.');
    }
    vehicles.add(Vehicle(id: _newId('v'), clientId: clientId, plate: normalizedPlate, brand: brand.trim(), model: model.trim(), year: year, kilometers: kilometers));
    notifyListeners();
  }

  void addPart({required String name, required String sku, required double costPrice, required double salePrice, required int stock, required int minimumStock}) {
    if (name.trim().isEmpty || sku.trim().isEmpty) throw StateError('Informe o nome e o SKU da peça.');
    if (costPrice < 0 || salePrice < 0 || stock < 0 || minimumStock < 0) throw StateError('Os valores e quantidades não podem ser negativos.');
    if (parts.any((part) => part.sku.toLowerCase() == sku.trim().toLowerCase())) throw StateError('Já existe uma peça com esse SKU.');
    parts.add(Part(id: _newId('p'), name: name.trim(), sku: sku.trim(), costPrice: costPrice, salePrice: salePrice, stock: stock, minimumStock: minimumStock));
    notifyListeners();
  }

  void adjustStock(String partId, int delta) {
    final part = parts.firstWhere((item) => item.id == partId);
    if (part.stock + delta < 0) throw StateError('O estoque não pode ficar negativo.');
    part.stock += delta;
    notifyListeners();
  }

  ServiceOrder createOrder({required String vehicleId, required String reportedDefect, required double laborSubtotal}) {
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
    notifyListeners();
    return order;
  }

  /// Regra 1: a peça é debitada no momento em que é incluída na OS.
  /// Se não houver saldo suficiente, a operação é bloqueada e nada é alterado.
  void addPartToOrder({required String orderId, required String partId, required int quantity}) {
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
    order.approvedTotal = null;
    if (order.status == OrderStatus.inProgress || order.status == OrderStatus.waitingForParts) {
      order.status = OrderStatus.awaitingApproval;
    }
    notifyListeners();
  }

  /// Regra 2: grava o total exato da OS e só então permite iniciar a execução.
  void approveQuoteAndStart(String orderId) {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.status != OrderStatus.awaitingApproval) throw StateError('A OS não está aguardando aprovação.');
    order.approvedTotal = order.total;
    order.quoteApproved = true;
    for (final item in order.items) {
      item.approved = true;
    }
    order.status = OrderStatus.inProgress;
    notifyListeners();
  }

  void setTechnicalReport(String orderId, String report) {
    final order = orders.firstWhere((item) => item.id == orderId);
    order.technicalReport = report.trim();
    notifyListeners();
  }

  void setWaitingForParts(String orderId) {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (order.status != OrderStatus.inProgress) {
      throw StateError('Somente uma OS em execução pode aguardar peças.');
    }
    order.status = OrderStatus.waitingForParts;
    notifyListeners();
  }

  void markReadyForDelivery(String orderId) {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (!order.quoteApproved || order.hasUnapprovedItems) throw StateError('A OS possui orçamento ou itens sem aprovação.');
    if (order.status != OrderStatus.inProgress && order.status != OrderStatus.waitingForParts) {
      throw StateError('A OS precisa estar em execução ou aguardando peças.');
    }
    order.status = OrderStatus.readyForDelivery;
    notifyListeners();
  }

  void recordPayment(String orderId, double amount) {
    if (amount <= 0) throw StateError('Informe um valor de pagamento maior que zero.');
    final order = orders.firstWhere((item) => item.id == orderId);
    if (!order.quoteApproved) throw StateError('Aprove o orçamento antes de registrar o pagamento.');
    if (order.paidAmount + amount > order.total + 0.001) throw StateError('O pagamento não pode ultrapassar o total da OS.');
    order.paidAmount += amount;
    notifyListeners();
  }

  /// Regra 3: não conclui se houver saldo pendente ou orçamento/itens não aprovados.
  void completeAndDeliver(String orderId) {
    final order = orders.firstWhere((item) => item.id == orderId);
    if (!order.quoteApproved || order.hasUnapprovedItems) throw StateError('Não é possível concluir: existe orçamento ou item sem aprovação.');
    if (order.pendingAmount > 0.009) throw StateError('Não é possível concluir: falta receber ${money(order.pendingAmount)}.');
    if (order.status != OrderStatus.readyForDelivery) throw StateError('Marque a OS como pronta para entrega antes de concluir.');
    order.status = OrderStatus.completedDelivered;
    notifyListeners();
  }

  int get lowStockCount => parts.where((part) => part.isLowStock).length;
  int get openOrdersCount => orders.where((order) => ![OrderStatus.completedDelivered, OrderStatus.canceled].contains(order.status)).length;
  double get receivedAmount => orders.fold<double>(0, (sum, order) => sum + order.paidAmount);
}

String money(num value) => 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
String dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
