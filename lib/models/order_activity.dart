class OrderMessage {
  OrderMessage({
    required this.id,
    required this.serviceOrderId,
    required this.senderName,
    required this.senderRole,
    required this.message,
    required this.sentAt,
  });

  final String id;
  final String serviceOrderId;
  final String senderName;
  final String senderRole;
  final String message;
  final DateTime sentAt;
}

class OrderUpdate {
  OrderUpdate({
    required this.id,
    required this.serviceOrderId,
    required this.title,
    required this.description,
    required this.actor,
    required this.createdAt,
  });

  final String id;
  final String serviceOrderId;
  final String title;
  final String description;
  final String actor;
  final DateTime createdAt;
}
