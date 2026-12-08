class NotificationModel {
  final String id;
  final String targetRole;
  final String title;
  final String message;
  final String timeLabel;
  final String category;
  final bool read;

  const NotificationModel({
    required this.id,
    required this.targetRole,
    required this.title,
    required this.message,
    required this.timeLabel,
    required this.category,
    required this.read,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: (json['id'] ?? '').toString(),
      targetRole: (json['targetRole'] ?? json['target_role'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      timeLabel: (json['timeLabel'] ?? json['time_label'] ?? '').toString(),
      category: (json['category'] ?? 'INFO').toString(),
      read: json['read'] == true || json['is_read'] == 1,
    );
  }
}
