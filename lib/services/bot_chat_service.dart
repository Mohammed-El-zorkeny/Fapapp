import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'storage_service.dart';

/// What the server answered to one call of the management assistant.
class BotChatReply {
  /// The call succeeded.
  final bool ok;

  /// The server's error code (PIN_WRONG, NOT_ALLOWED...). Null when the server could not be reached.
  final String? code;

  /// A message for the user, in Arabic.
  final String message;

  final Map<String, dynamic> data;

  const BotChatReply({
    required this.ok,
    this.code,
    this.message = '',
    this.data = const {},
  });
}

/// The management assistant (chat over the ERP data). The server decides who may use it: the signed-in user must
/// be on the assistant's list and give the assistant's PIN. The PIN is kept on this phone until logout.
class BotChatService {
  static const String _pinKey = 'bot_chat_pin';
  static const Duration _timeout = Duration(seconds: 25);

  final StorageService _storage = StorageService();

  Future<String?> savedPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pinKey);
  }

  Future<void> _savePin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, pin);
  }

  Future<void> forgetPin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinKey);
  }

  Future<BotChatReply> _post(String path, Map<String, dynamic> body) async {
    try {
      final token = await _storage.getToken();
      final response = await http
          .post(
            Uri.parse('${ApiService.baseUrl}/bot/$path'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token ?? ""}',
            },
            body: json.encode(body),
          )
          .timeout(_timeout);
      final decoded = json.decode(utf8.decode(response.bodyBytes));
      final data = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
      if (response.statusCode == 200 && data['status'] == 'success') {
        return BotChatReply(ok: true, data: data);
      }
      return BotChatReply(
        ok: false,
        code: (data['errorCode'] ?? 'SERVER_ERROR').toString(),
        message: (data['messageAr'] ?? 'حدث خطأ غير متوقع.').toString(),
        data: data,
      );
    } catch (_) {
      return const BotChatReply(
        ok: false,
        message: 'تعذّر الاتصال بالخادم. يُرجى التحقق من الاتصال بالإنترنت.',
      );
    }
  }

  /// Whether this user may use the assistant: data['allowed'], and data['pinAccepted'] when a PIN was sent.
  Future<BotChatReply> access({String? pin}) {
    return _post('access', {'pin': pin});
  }

  /// Checks a PIN the user typed, and keeps it when the server accepts it.
  Future<BotChatReply> enterPin(String pin) async {
    final reply = await access(pin: pin);
    if (reply.ok && reply.data['pinAccepted'] == true) {
      await _savePin(pin);
    }
    return reply;
  }

  /// Sends a question; data['id'] identifies it for [answer].
  Future<BotChatReply> ask(String question, String conversationId) async {
    return _post('ask', {
      'pin': await savedPin(),
      'question': question,
      'conversationId': conversationId,
    });
  }

  /// The state of a question: data['state'] is waiting, done or failed; data['answer'] holds the text and
  /// data['files'] the report files made for it (name, kind, size, path under the assistant's service).
  Future<BotChatReply> answer(Object id) async {
    return _post('answer', {'pin': await savedPin(), 'id': id});
  }
}
