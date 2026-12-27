import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/chat_session.dart';
import '../models/message.dart';
import '../models/user.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class SseEvent {
  final String event;
  final Map<String, dynamic> data;

  const SseEvent({required this.event, required this.data});
}

class AuthResult {
  final AppUser user;
  final String token;

  const AuthResult({required this.user, required this.token});
}

class SessionDetailResult {
  final ChatSession session;
  final List<ChatMessage> messages;

  const SessionDetailResult({required this.session, required this.messages});
}

class ApiClient {
  String baseUrl;
  String? token;

  ApiClient({required this.baseUrl, this.token});

  Uri _uri(String path) => Uri.parse('$baseUrl/api$path');

  Map<String, String> _headers({bool jsonBody = true, bool sse = false}) {
    final map = <String, String>{
      'Accept': sse ? 'text/event-stream' : 'application/json',
    };
    if (jsonBody) {
      map['Content-Type'] = 'application/json';
    }
    if (token != null && token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    return map;
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded['message'] is String && (decoded['message'] as String).isNotEmpty) {
          return decoded['message'] as String;
        }
        if (decoded['errors'] is Map<String, dynamic>) {
          final errors = decoded['errors'] as Map<String, dynamic>;
          for (final entry in errors.values) {
            if (entry is List && entry.isNotEmpty) {
              return entry.first.toString();
            }
          }
        }
      }
    } catch (_) {}

    if (response.statusCode == 401) {
      return 'Sesi login telah berakhir. Silakan login kembali.';
    }
    if (response.statusCode == 429) {
      return 'Terlalu banyak permintaan. Tunggu sebentar lalu coba lagi.';
    }
    return 'Permintaan gagal (HTTP ${response.statusCode}).';
  }

  Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(_uri('/health'), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required String deviceName,
  }) async {
    final response = await _send(
      () => http
          .post(
            _uri('/auth/register'),
            headers: _headers(),
            body: jsonEncode({
              'name': name,
              'email': email,
              'password': password,
              'password_confirmation': passwordConfirmation,
              'device_name': deviceName,
            }),
          )
          .timeout(const Duration(seconds: 20)),
    );

    if (response.statusCode != 201) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return AuthResult(
      user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      token: data['token'] as String,
    );
  }

  Future<AuthResult> login({
    required String email,
    required String password,
    required String deviceName,
  }) async {
    final response = await _send(
      () => http
          .post(
            _uri('/auth/login'),
            headers: _headers(),
            body: jsonEncode({
              'email': email,
              'password': password,
              'device_name': deviceName,
            }),
          )
          .timeout(const Duration(seconds: 20)),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return AuthResult(
      user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      token: data['token'] as String,
    );
  }

  Future<AppUser> me() async {
    final response = await _send(
      () => http
          .get(_uri('/auth/me'), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 15)),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await http
          .post(_uri('/auth/logout'), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Abaikan error saat logout agar user tetap bisa keluar secara lokal.
    }
  }

  Future<List<ChatSession>> listSessions() async {
    final response = await _send(
      () => http
          .get(_uri('/sessions'), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 15)),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final items = (data['sessions'] as List<dynamic>? ?? []);
    return items
        .map((e) => ChatSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatSession> createSession({String? title}) async {
    final response = await _send(
      () => http
          .post(
            _uri('/sessions'),
            headers: _headers(),
            body: jsonEncode({if (title != null && title.isNotEmpty) 'title': title}),
          )
          .timeout(const Duration(seconds: 15)),
    );

    if (response.statusCode != 201) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ChatSession.fromJson(data['session'] as Map<String, dynamic>);
  }

  Future<SessionDetailResult> openSession(int sessionId) async {
    final response = await _send(
      () => http
          .get(_uri('/sessions/$sessionId'), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 15)),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final sessionMap = data['session'] as Map<String, dynamic>;
    final rawMessages = (sessionMap['messages'] as List<dynamic>? ?? []);

    return SessionDetailResult(
      session: ChatSession.fromJson(sessionMap),
      messages: rawMessages
          .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ChatSession> renameSession(int sessionId, String title) async {
    final response = await _send(
      () => http
          .patch(
            _uri('/sessions/$sessionId'),
            headers: _headers(),
            body: jsonEncode({'title': title}),
          )
          .timeout(const Duration(seconds: 15)),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ChatSession.fromJson(data['session'] as Map<String, dynamic>);
  }

  Future<void> deleteSession(int sessionId) async {
    final response = await _send(
      () => http
          .delete(_uri('/sessions/$sessionId'), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 15)),
    );

    if (response.statusCode != 200) {
      throw ApiException(_extractErrorMessage(response), statusCode: response.statusCode);
    }
  }

  /// Kirim pertanyaan dan alirkan event SSE dari backend Laravel.
  Stream<SseEvent> streamMessage({
    required int sessionId,
    required String content,
    required http.Client client,
    String reasoningEffort = 'low',
  }) async* {
    final request = http.Request('POST', _uri('/sessions/$sessionId/messages/stream'));
    request.headers.addAll(_headers(jsonBody: true, sse: true));
    request.body = jsonEncode({
      'content': content,
      'reasoning_effort': reasoningEffort,
    });

    final http.StreamedResponse response;
    try {
      response = await client.send(request).timeout(const Duration(seconds: 150));
    } on TimeoutException {
      throw const ApiException('Waktu tunggu habis. Silakan coba lagi.');
    } on SocketException {
      throw const ApiException('Tidak dapat terhubung ke server backend. Periksa URL backend & koneksi internet.');
    } on http.ClientException catch (e) {
      throw ApiException('Koneksi terputus: ${e.message}');
    }

    if (response.statusCode != 200) {
      final bodyText = await response.stream.bytesToString();
      final fake = http.Response(bodyText, response.statusCode);
      throw ApiException(_extractErrorMessage(fake), statusCode: response.statusCode);
    }

    String currentEvent = 'message';
    final dataLines = <String>[];

    final lines = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final rawData = dataLines.join('\n');
          dataLines.clear();
          try {
            final parsed = jsonDecode(rawData);
            if (parsed is Map<String, dynamic>) {
              yield SseEvent(event: currentEvent, data: parsed);
            }
          } catch (_) {
            yield SseEvent(event: currentEvent, data: {'raw': rawData});
          }
          currentEvent = 'message';
        }
        continue;
      }

      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() action) async {
    try {
      return await action();
    } on TimeoutException {
      throw const ApiException('Koneksi ke backend timeout. Periksa server dan coba lagi.');
    } on SocketException {
      throw const ApiException('Tidak dapat terhubung ke server backend. Periksa URL backend di Pengaturan.');
    } on http.ClientException catch (e) {
      throw ApiException('Gagal menghubungi server: ${e.message}');
    }
  }
}
