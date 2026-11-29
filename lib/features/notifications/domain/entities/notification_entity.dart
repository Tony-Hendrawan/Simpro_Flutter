class AppNotificationEntity {
  final String id;
  final String type;
  final String title;
  final String message;
  final String? targetType;
  final int? targetId;
  final bool isRead;
  final String timeAgo;
  final String? createdAt;

  const AppNotificationEntity({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.targetType,
    this.targetId,
    required this.isRead,
    required this.timeAgo,
    this.createdAt,
  });

  AppNotificationEntity copyWith({bool? isRead}) {
    return AppNotificationEntity(
      id: id,
      type: type,
      title: title,
      message: message,
      targetType: targetType,
      targetId: targetId,
      isRead: isRead ?? this.isRead,
      timeAgo: timeAgo,
      createdAt: createdAt,
    );
  }

  factory AppNotificationEntity.fromJson(Map<String, dynamic> json) {
    return AppNotificationEntity(
      id: '${json['id'] ?? ''}',
      type: json['type'] as String? ?? '',
      title: json['title'] as String? ?? 'Pemberitahuan',
      message: json['message'] as String? ?? '',
      targetType: json['target_type'] as String?,
      targetId: (json['target_id'] as num?)?.toInt(),
      isRead: json['is_read'] as bool? ?? false,
      timeAgo: json['time_ago'] as String? ?? '',
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'message': message,
        'target_type': targetType,
        'target_id': targetId,
        'is_read': isRead,
        'time_ago': timeAgo,
        'created_at': createdAt,
      };
}
