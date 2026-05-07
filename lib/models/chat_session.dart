class ChatSession {
  final int id;
  final String? deviceType;
  final String? symptom;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SessionUser? customer;
  final SessionUser? technician;
  final Map<String, dynamic>? review;
  final List<SessionMessage> messages;

  ChatSession({
    required this.id,
    this.deviceType,
    this.symptom,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.customer,
    this.technician,
    this.review,
    required this.messages,
  });

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    return ChatSession(
      id: json['id'],
      deviceType: json['deviceType'],
      symptom: json['symptom'],
      status: json['status'],
      createdAt: DateTime.parse(json['createdAt']).toLocal(),
      updatedAt: DateTime.parse(json['updatedAt']).toLocal(),
      customer: json['user'] != null ? SessionUser.fromJson(json['user']) : null,
      technician: json['technician'] != null
          ? SessionUser.fromJson(json['technician'])
          : null,
      review: json['review'],
      messages: (json['messages'] as List?)
              ?.map((m) => SessionMessage.fromJson(m))
              .toList() ??
          [],
    );
  }
}

class SessionUser {
  final int id;
  final String? fullName;
  final String? avatarUrl;
  final String role;
  final String? phoneNumber;

  SessionUser({
    required this.id,
    this.fullName,
    this.avatarUrl,
    required this.role,
    this.phoneNumber,
  });

  factory SessionUser.fromJson(Map<String, dynamic> json) {
    return SessionUser(
      id: json['id'],
      fullName: json['fullName'],
      avatarUrl: json['avatarUrl'],
      role: json['role'] ?? 'USER',
      phoneNumber: json['phoneNumber'],
    );
  }
}

class SessionMessage {
  final int id;
  final String type;
  final String content;
  final DateTime createdAt;
  final Map<String, dynamic>? metadata;
  final String? senderName;

  SessionMessage({
    required this.id,
    required this.type,
    required this.content,
    required this.createdAt,
    this.metadata,
    this.senderName,
  });

  factory SessionMessage.fromJson(Map<String, dynamic> json) {
    return SessionMessage(
      id: json['id'],
      type: json['type'],
      content: json['content'],
      createdAt: DateTime.parse(json['createdAt']).toLocal(),
      metadata: json['metadata'],
      senderName: json['sender']?['fullName'],
    );
  }
}
