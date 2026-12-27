class ChatSession {
  final int id;
  final String title;
  final int messagesCount;
  final DateTime? updatedAt;

  const ChatSession({
    required this.id,
    required this.title,
    this.messagesCount = 0,
    this.updatedAt,
  });

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    return ChatSession(
      id: json['id'] as int,
      title: (json['title'] ?? 'Percakapan Baru') as String,
      messagesCount: (json['messages_count'] ?? 0) as int,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  ChatSession copyWith({
    String? title,
    int? messagesCount,
    DateTime? updatedAt,
  }) {
    return ChatSession(
      id: id,
      title: title ?? this.title,
      messagesCount: messagesCount ?? this.messagesCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
