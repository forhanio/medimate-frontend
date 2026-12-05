class AdminModerationReport {
  const AdminModerationReport({
    required this.reportId,
    required this.contentType,
    required this.contentId,
    required this.reason,
    required this.content,
    required this.createdAt,
    this.contentTitle,
    this.authorUsername,
  });

  final String reportId;
  final String contentType;
  final String contentId;
  final String reason;
  final String content;
  final DateTime createdAt;
  final String? contentTitle;
  final String? authorUsername;

  factory AdminModerationReport.fromJson(Map<String, dynamic> json) {
    String requiredString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid moderation report field: $key');
      }
      return value;
    }

    final type = requiredString('content_type');
    if (type != 'POST' && type != 'COMMENT') {
      throw const FormatException('Invalid moderation content type');
    }
    final createdAt = DateTime.tryParse('${json['created_at'] ?? ''}');
    if (createdAt == null) {
      throw const FormatException('Invalid moderation report date');
    }
    return AdminModerationReport(
      reportId: requiredString('report_id'),
      contentType: type,
      contentId: requiredString('content_id'),
      reason: requiredString('reason'),
      content: requiredString('content'),
      createdAt: createdAt,
      contentTitle: json['content_title'] is String
          ? json['content_title'] as String
          : null,
      authorUsername: json['author_username'] is String
          ? json['author_username'] as String
          : null,
    );
  }
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.createdAt,
    this.reason,
  });

  final String id;
  final String action;
  final String targetType;
  final String targetId;
  final DateTime createdAt;
  final String? reason;

  bool get canRestore =>
      action == 'HIDE_POST' ||
      action == 'HIDE_COMMENT' ||
      action == 'SUSPEND_USER';

  factory AdminAuditEntry.fromJson(Map<String, dynamic> json) {
    String value(String key) {
      final item = json[key];
      if (item is! String || item.trim().isEmpty) {
        throw FormatException('Invalid admin audit field: $key');
      }
      return item;
    }

    final targetType = value('target_type');
    if (targetType != 'POST' &&
        targetType != 'COMMENT' &&
        targetType != 'REPORT' &&
        targetType != 'USER') {
      throw const FormatException('Invalid admin audit target type');
    }
    final createdAt = DateTime.tryParse('${json['created_at'] ?? ''}');
    if (createdAt == null) {
      throw const FormatException('Invalid admin audit date');
    }
    return AdminAuditEntry(
      id: value('id'),
      action: value('action'),
      targetType: targetType,
      targetId: value('target_id'),
      createdAt: createdAt,
      reason: json['reason'] is String ? json['reason'] as String : null,
    );
  }
}

class AdminAccount {
  const AdminAccount({
    required this.id,
    required this.username,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String username;
  final String status;
  final DateTime createdAt;

  factory AdminAccount.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final username = json['username'];
    final status = json['account_status'];
    final createdAt = DateTime.tryParse('${json['created_at'] ?? ''}');
    if (id is! String ||
        id.isEmpty ||
        username is! String ||
        username.isEmpty ||
        (status != 'ACTIVE' && status != 'SUSPENDED') ||
        createdAt == null) {
      throw const FormatException('Invalid administrator account record');
    }
    return AdminAccount(
      id: id,
      username: username,
      status: status as String,
      createdAt: createdAt,
    );
  }
}
