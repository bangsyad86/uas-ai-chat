class ChatMessage {
  final int? id;
  final String role; // 'user' | 'assistant' | 'system'
  final String content;
  final DateTime? createdAt;
  final bool isStreaming;
  final bool isError;

  const ChatMessage({
    this.id,
    required this.role,
    required this.content,
    this.createdAt,
    this.isStreaming = false,
    this.isError = false,
  });

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as int?,
      role: (json['role'] ?? 'assistant') as String,
      content: (json['content'] ?? '') as String,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  ChatMessage copyWith({
    int? id,
    String? content,
    bool? isStreaming,
    bool? isError,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role,
      content: content ?? this.content,
      createdAt: createdAt,
      isStreaming: isStreaming ?? this.isStreaming,
      isError: isError ?? this.isError,
    );
  }
}
