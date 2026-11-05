import 'package:flutter_test/flutter_test.dart';
import 'package:autofix_pro/data/app_store.dart';
import 'package:autofix_pro/models/service_order.dart';

void main() {
  group('Regras de negócio da AutoFix Pro', () {
    late AppStore store;

    setUp(() {
      store = AppStore();
    });

    tearDown(() {
      store.dispose();
    });

    test('bloqueia inclusão de peça quando o estoque é insuficiente', () {
      final order = store.orders.first;
      final part = store.parts.firstWhere((item) => item.id == 'p3');
      final initialStock = part.stock;

      expect(
        () => store.addPartToOrder(orderId: order.id, partId: part.id, quantity: initialStock + 1),
        throwsA(isA<StateError>()),
      );
      expect(part.stock, initialStock);
    });

    test('debitá estoque ao inserir uma peça na OS', () {
      final order = store.createOrder(vehicleId: 'v1', reportedDefect: 'Troca de filtro', laborSubtotal: 50);
      final part = store.parts.firstWhere((item) => item.id == 'p2');
      final initialStock = part.stock;

      store.addPartToOrder(orderId: order.id, partId: part.id, quantity: 2);

      expect(part.stock, initialStock - 2);
      expect(order.partsSubtotal, part.salePrice * 2);
      expect(order.total, order.partsSubtotal + order.laborSubtotal);
    });

    test('cliente cria solicitação vinculada somente ao próprio veículo', () {
      final order = store.createClientRequest(
        clientId: 'c1',
        vehicleId: 'v1',
        reportedDefect: 'Barulho ao frear',
      );
      expect(order.vehicleId, 'v1');
      expect(order.laborSubtotal, 0);
      expect(store.ordersForClient('c1').any((item) => item.id == order.id), isTrue);
      expect(() => store.createClientRequest(clientId: 'c1', vehicleId: 'v2', reportedDefect: 'Teste'), throwsA(isA<StateError>()));
    });

    test('não permite aprovar uma solicitação sem orçamento', () {
      final order = store.createClientRequest(clientId: 'c1', vehicleId: 'v1', reportedDefect: 'Ruído no motor');
      expect(() => store.approveQuoteAndStart(order.id), throwsA(isA<StateError>()));
      expect(order.status, OrderStatus.awaitingApproval);
    });

    test('cliente pode conversar e recusar um orçamento aguardando aprovação', () {
      final order = store.orders.first;
      store.sendMessage(orderId: order.id, senderName: 'Cliente', senderRole: 'client', message: 'Tenho uma dúvida.');
      store.declineQuote(order.id, 'Quero conversar sobre o valor.');
      expect(store.messagesForOrder(order.id).last.message, contains('Não aprovei o orçamento'));
      expect(order.quoteDeclined, isTrue);
      expect(store.updatesForOrder(order.id).any((item) => item.title == 'Orçamento recusado'), isTrue);
    });

    test('mecânico define a mão de obra antes da aprovação', () {
      final order = store.createClientRequest(clientId: 'c1', vehicleId: 'v1', reportedDefect: 'Revisão');
      store.setLaborSubtotal(order.id, 150);
      expect(order.total, 150);
      store.approveQuoteAndStart(order.id);
      expect(() => store.setLaborSubtotal(order.id, 200), throwsA(isA<StateError>()));
    });

    test('só permite concluir a OS depois da aprovação e da quitação', () {
      final order = store.createOrder(vehicleId: 'v1', reportedDefect: 'Revisão', laborSubtotal: 50);
      store.addPartToOrder(orderId: order.id, partId: 'p2', quantity: 1);

      store.approveQuoteAndStart(order.id);
      expect(order.status, OrderStatus.inProgress);
      expect(order.approvedTotal, order.total);

      store.markReadyForDelivery(order.id);
      expect(() => store.completeAndDeliver(order.id), throwsA(isA<StateError>()));

      store.recordPayment(order.id, order.total);
      store.completeAndDeliver(order.id);
      expect(order.status, OrderStatus.completedDelivered);
    });
  });
}
