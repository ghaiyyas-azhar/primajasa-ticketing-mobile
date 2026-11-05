/// Notification (table `notifications`, primary key `notification_id`).
class Notification {
  const Notification({
    required this.notificationId,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    this.createdAt,
  });

  final int notificationId;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final DateTime? createdAt;

  factory Notification.fromJson(Map<String, dynamic> json) {
    return Notification(
      notificationId: json['notification_id'] as int? ?? 0,
      type: json['type'] as String? ?? 'info',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.tryParse('${json['created_at']}'),
    );
  }
}
