import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../config/api_config.dart';
import '../models/message.dart';

class WsService {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  final _messageController = StreamController<MessageModel>.broadcast();
  final _typingController = StreamController<({int fromUserId, bool isTyping})>.broadcast();
  final _readController = StreamController<int>.broadcast();

  Stream<MessageModel> get onMessage => _messageController.stream;
  Stream<({int fromUserId, bool isTyping})> get onTyping => _typingController.stream;
  Stream<int> get onMessagesRead => _readController.stream;

  void connect(String token) {
    disconnect();
    final uri = Uri.parse('${ApiConfig.wsBaseUrl}/ws');
    try {
      _channel = WebSocketChannel.connect(uri);
      // Authenticate via first message instead of query string
      _channel!.sink.add(jsonEncode({'type': 'auth', 'token': token}));

      _sub = _channel!.stream.listen(
        (raw) {
          try {
            final data = jsonDecode(raw.toString()) as Map<String, dynamic>;
            final type = data['type'] as String?;
            if (type == 'new_message' && data['message'] != null) {
              _messageController.add(
                MessageModel.fromJson(data['message'] as Map<String, dynamic>),
              );
            } else if (type == 'typing' && data['from_user_id'] != null) {
              _typingController.add((
                fromUserId: (data['from_user_id'] as num).toInt(),
                isTyping: data['is_typing'] == true,
              ));
            } else if (type == 'messages_read' && data['by_user_id'] != null) {
              _readController.add((data['by_user_id'] as num).toInt());
            }
          } catch (_) {
            // Ignore malformed events
          }
        },
        onError: (_) {},
        onDone: () {},
      );
    } catch (_) {
      // REST fallback still works if WebSocket fails
    }
  }

  void sendTyping(int toUserId, bool isTyping) {
    try {
      _channel?.sink.add(jsonEncode({
        'type': 'typing',
        'to_user_id': toUserId,
        'is_typing': isTyping,
      }));
    } catch (_) {}
  }

  void disconnect() {
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    disconnect();
    _messageController.close();
    _typingController.close();
    _readController.close();
  }
}
