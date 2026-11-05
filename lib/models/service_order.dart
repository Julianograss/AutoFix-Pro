class OrderItem {
  OrderItem({
    required this.partId,
    required this.partName,
    required this.quantity,
    required this.unitPrice,
    this.approved = true,
  });

  final String partId;
  final String partName;
  int quantity;
  final double unitPrice;
  bool approved;

  double get subtotal => quantity * unitPrice;
}

class ServiceOrder {
  ServiceOrder({
    required this.id,
    required this.protocol,
    required this.vehicleId,
    required this.reportedDefect,
    required this.openedAt,
    required this.laborSubtotal,
    this.status = OrderStatus.awaitingApproval,
    this.technicalReport = '',
    this.approvedTotal,
    this.paidAmount = 0,
    this.quoteApproved = false,
    this.quoteDeclined = false,
    this.quoteDeclineReason = '',
  });

  final String id;
  final String protocol;
  final String vehicleId;
  String reportedDefect;
  String technicalReport;
  final DateTime openedAt;
  double laborSubtotal;
  OrderStatus status;
  double? approvedTotal;
  double paidAmount;
  bool quoteApproved;
  bool quoteDeclined;
  String quoteDeclineReason;
  final List<OrderItem> items = [];

  double get partsSubtotal => items.fold<double>(0, (sum, item) => sum + item.subtotal);
  double get total => partsSubtotal + laborSubtotal;
  double get pendingAmount => (total - paidAmount).clamp(0, double.infinity).toDouble();
  bool get hasUnapprovedItems => items.any((item) => !item.approved);
}

enum OrderStatus {
  awaitingApproval,
  inProgress,
  waitingForParts,
  readyForDelivery,
  completedDelivered,
  canceled,
}

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
        OrderStatus.awaitingApproval => 'Aguardando aprovação',
        OrderStatus.inProgress => 'Em execução',
        OrderStatus.waitingForParts => 'Aguardando peças',
        OrderStatus.readyForDelivery => 'Pronta para entrega',
        OrderStatus.completedDelivered => 'Concluída / entregue',
        OrderStatus.canceled => 'Cancelada',
      };
}
