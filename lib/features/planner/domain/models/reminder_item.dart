/// Local in-app reminder entity stored in SQLite `in_app_reminders`.
class ReminderItem {
  final String id;
  final String userId;
  final String entityType; // 'task', 'exam', 'class', 'event', 'attendance', 'custom'
  final String entityId;
  final String title;
  final String body;
  final DateTime triggerAt;
  final bool isRead;
  final bool isDismissed;
  final DateTime createdAt;

  const ReminderItem({
    required this.id,
    required this.userId,
    required this.entityType,
    required this.entityId,
    required this.title,
    required this.body,
    required this.triggerAt,
    this.isRead = false,
    this.isDismissed = false,
    required this.createdAt,
  });

  bool get isDue => !triggerAt.isAfter(DateTime.now());

  ReminderItem copyWith({
    String? id,
    String? userId,
    String? entityType,
    String? entityId,
    String? title,
    String? body,
    DateTime? triggerAt,
    bool? isRead,
    bool? isDismissed,
    DateTime? createdAt,
  }) {
    return ReminderItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      title: title ?? this.title,
      body: body ?? this.body,
      triggerAt: triggerAt ?? this.triggerAt,
      isRead: isRead ?? this.isRead,
      isDismissed: isDismissed ?? this.isDismissed,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'entity_type': entityType,
        'entity_id': entityId,
        'title': title,
        'body': body,
        'trigger_at': triggerAt.toIso8601String(),
        'is_read': isRead ? 1 : 0,
        'is_dismissed': isDismissed ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory ReminderItem.fromMap(Map<String, dynamic> map) {
    return ReminderItem(
      id: map['id'] as String,
      userId: map['user_id'] as String? ?? 'guest',
      entityType: map['entity_type'] as String? ?? 'task',
      entityId: map['entity_id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      triggerAt: map['trigger_at'] != null
          ? DateTime.tryParse(map['trigger_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isRead: map['is_read'] == 1 || map['is_read'] == true,
      isDismissed: map['is_dismissed'] == 1 || map['is_dismissed'] == true,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
