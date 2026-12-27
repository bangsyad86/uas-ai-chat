import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/api_client.dart';
import '../models/chat_session.dart';
import '../models/message.dart';

class ChatProvider extends ChangeNotifier {
  final ApiClient apiClient;

  List<ChatSession> _sessions = [];
  ChatSession? _activeSession;
  List<ChatMessage> _messages = [];

  bool _isLoadingSessions = false;
  bool _isLoadingMessages = false;
  bool _isStreaming = false;
  String? _statusText;
  String? _errorMessage;
  String? _failedPrompt;
  String _reasoningEffort = 'low';

  http.Client? _activeStreamClient;

  ChatProvider({required this.apiClient});

  List<ChatSession> get sessions => _sessions;
  ChatSession? get activeSession => _activeSession;
  List<ChatMessage> get messages => _messages;
  bool get isLoadingSessions => _isLoadingSessions;
  bool get isLoadingMessages => _isLoadingMessages;
  bool get isStreaming => _isStreaming;
  String? get statusText => _statusText;
  String? get errorMessage => _errorMessage;
  String? get failedPrompt => _failedPrompt;
  String get reasoningEffort => _reasoningEffort;

  void setReasoningEffort(String effort) {
    if (effort == 'low' || effort == 'medium' || effort == 'high') {
      _reasoningEffort = effort;
      notifyListeners();
    }
  }

  void reset() {
    stopStreaming();
    _sessions = [];
    _activeSession = null;
    _messages = [];
    _statusText = null;
    _errorMessage = null;
    _failedPrompt = null;
    notifyListeners();
  }

  Future<void> loadSessions() async {
    _isLoadingSessions = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _sessions = await apiClient.listSessions();
      if (_activeSession == null && _sessions.isNotEmpty) {
        await openSession(_sessions.first.id);
      }
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } finally {
      _isLoadingSessions = false;
      notifyListeners();
    }
  }

  Future<ChatSession?> createSession({String? title}) async {
    _errorMessage = null;
    try {
      final session = await apiClient.createSession(title: title);
      _sessions.insert(0, session);
      _activeSession = session;
      _messages = [];
      _failedPrompt = null;
      _statusText = null;
      notifyListeners();
      return session;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<void> openSession(int sessionId) async {
    stopStreaming();
    _isLoadingMessages = true;
    _errorMessage = null;
    _failedPrompt = null;
    _statusText = null;
    notifyListeners();

    try {
      final detail = await apiClient.openSession(sessionId);
      _activeSession = detail.session;
      _messages = detail.messages;
      _upsertSession(detail.session);
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  Future<void> renameSession(int sessionId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;

    try {
      final updated = await apiClient.renameSession(sessionId, trimmed);
      _upsertSession(updated);
      if (_activeSession?.id == sessionId) {
        _activeSession = updated;
      }
      notifyListeners();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> deleteSession(int sessionId) async {
    try {
      await apiClient.deleteSession(sessionId);
      _sessions.removeWhere((s) => s.id == sessionId);
      if (_activeSession?.id == sessionId) {
        _activeSession = null;
        _messages = [];
        if (_sessions.isNotEmpty) {
          await openSession(_sessions.first.id);
        }
      }
      notifyListeners();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isStreaming) return;

    _errorMessage = null;
    _failedPrompt = null;

    // Buat sesi baru otomatis jika belum ada sesi aktif.
    if (_activeSession == null) {
      final created = await createSession();
      if (created == null) return;
    }

    final sessionId = _activeSession!.id;

    // Tampilkan pesan user & bubble asisten kosong (streaming).
    _messages.add(ChatMessage(role: 'user', content: text));
    final assistantIndex = _messages.length;
    _messages.add(const ChatMessage(
      role: 'assistant',
      content: '',
      isStreaming: true,
    ));

    _isStreaming = true;
    _statusText = 'Sedang berpikir...';
    notifyListeners();

    final client = http.Client();
    _activeStreamClient = client;
    var receivedAnyChunk = false;

    try {
      await for (final event in apiClient.streamMessage(
        sessionId: sessionId,
        content: text,
        client: client,
        reasoningEffort: _reasoningEffort,
      )) {
        switch (event.event) {
          case 'user_saved':
            final title = event.data['session_title'] as String?;
            if (title != null && _activeSession != null) {
              _activeSession = _activeSession!.copyWith(
                title: title,
                updatedAt: DateTime.now(),
              );
              _upsertSession(_activeSession!);
            }
            break;

          case 'status':
            final msg = event.data['message'] as String?;
            if (msg != null && msg.isNotEmpty) {
              _statusText = msg;
            }
            break;

          case 'chunk':
            final chunk = event.data['content'] as String? ?? '';
            if (chunk.isNotEmpty) {
              receivedAnyChunk = true;
              _statusText = null;
              final current = _messages[assistantIndex];
              _messages[assistantIndex] = current.copyWith(
                content: current.content + chunk,
                isStreaming: true,
              );
            }
            break;

          case 'done':
            final messageId = event.data['message_id'] as int?;
            final title = event.data['session_title'] as String?;
            _messages[assistantIndex] = _messages[assistantIndex].copyWith(
              id: messageId,
              isStreaming: false,
            );
            if (title != null && _activeSession != null) {
              _activeSession = _activeSession!.copyWith(
                title: title,
                updatedAt: DateTime.now(),
              );
              _upsertSession(_activeSession!);
            }
            _statusText = null;
            break;

          case 'error':
            final msg = event.data['message'] as String? ??
                'Terjadi kesalahan pada server model.';
            _handleStreamFailure(assistantIndex, msg, text, receivedAnyChunk);
            break;
        }
        notifyListeners();
      }

      if (_isStreaming) {
        final current = _messages[assistantIndex];
        if (current.content.isEmpty && !current.isError) {
          _handleStreamFailure(
            assistantIndex,
            'Koneksi berakhir sebelum jawaban diterima. Silakan coba lagi.',
            text,
            false,
          );
        } else {
          _messages[assistantIndex] = current.copyWith(isStreaming: false);
        }
      }
    } on ApiException catch (e) {
      if (assistantIndex < _messages.length) {
        _handleStreamFailure(assistantIndex, e.message, text, receivedAnyChunk);
      }
    } catch (_) {
      if (assistantIndex < _messages.length) {
        _handleStreamFailure(
          assistantIndex,
          'Terjadi gangguan koneksi. Silakan coba lagi.',
          text,
          receivedAnyChunk,
        );
      }
    } finally {
      client.close();
      if (identical(_activeStreamClient, client)) {
        _activeStreamClient = null;
      }
      _isStreaming = false;
      _statusText = null;
      notifyListeners();
    }
  }

  Future<void> retryLastMessage() async {
    final prompt = _failedPrompt;
    if (prompt == null || _isStreaming) return;

    // Hapus bubble error terakhir agar percakapan tetap rapi saat dicoba lagi.
    if (_messages.isNotEmpty && _messages.last.isError) {
      _messages.removeLast();
    }
    if (_messages.isNotEmpty &&
        _messages.last.isUser &&
        _messages.last.content == prompt) {
      _messages.removeLast();
    }
    notifyListeners();

    await sendMessage(prompt);
  }

  void stopStreaming() {
    _activeStreamClient?.close();
    _activeStreamClient = null;
    if (_isStreaming) {
      _isStreaming = false;
      _statusText = null;
      if (_messages.isNotEmpty && _messages.last.isStreaming) {
        _messages[_messages.length - 1] =
            _messages.last.copyWith(isStreaming: false);
      }
      notifyListeners();
    }
  }

  void _handleStreamFailure(
    int assistantIndex,
    String message,
    String originalPrompt,
    bool receivedAnyChunk,
  ) {
    _errorMessage = message;
    _failedPrompt = originalPrompt;
    _statusText = null;
    if (!receivedAnyChunk) {
      _messages[assistantIndex] = ChatMessage(
        role: 'assistant',
        content: message,
        isStreaming: false,
        isError: true,
      );
    } else {
      _messages[assistantIndex] = _messages[assistantIndex].copyWith(
        isStreaming: false,
        isError: true,
      );
    }
  }

  void _upsertSession(ChatSession updated) {
    final idx = _sessions.indexWhere((s) => s.id == updated.id);
    if (idx >= 0) {
      _sessions[idx] = updated;
    } else {
      _sessions.insert(0, updated);
    }
    _sessions.sort((a, b) {
      final at = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bt = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bt.compareTo(at);
    });
  }
}
