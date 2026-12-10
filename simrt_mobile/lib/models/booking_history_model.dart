class BookingHistoryModel {
  final String eventType;
  final String fromStatus;
  final String toStatus;
  final String description;
  final String actorName;
  final String actorNip;
  final String actorRole;
  final String changedAt;

  const BookingHistoryModel({
    required this.eventType,
    required this.fromStatus,
    required this.toStatus,
    required this.description,
    required this.actorName,
    this.actorNip = '',
    required this.actorRole,
    required this.changedAt,
  });

  factory BookingHistoryModel.fromJson(Map<String, dynamic> json) {
    return BookingHistoryModel(
      eventType: (json['eventType'] ?? 'STATUS').toString(),
      fromStatus: (json['fromStatus'] ?? '').toString(),
      toStatus: (json['toStatus'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      actorName: (json['actorName'] ?? 'SISTEM').toString(),
      actorNip: (json['actorNip'] ?? json['actor_nip'] ?? '').toString(),
      actorRole: (json['actorRole'] ?? 'SISTEM').toString(),
      changedAt: (json['changedAt'] ?? '').toString(),
    );
  }
}
