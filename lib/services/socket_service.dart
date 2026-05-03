import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../models/message.dart';

final socketServiceProvider = Provider<SocketService>((ref) {
  return SocketService();
});

class SocketService {
  IO.Socket? socket;
  String? _currentUserId;
  final _messageController = StreamController<Message>.broadcast();
  final _typingController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Message> get messages => _messageController.stream;
  Stream<Map<String, dynamic>> get typingStatus => _typingController.stream;

  void connect(String userId, String serverUrl) {
    // 1. If switching users, disconnect the old one
    if (_currentUserId != null && _currentUserId != userId) {
      print('Switching user from $_currentUserId to $userId. Disconnecting old socket.');
      socket?.dispose();
      socket = null;
    }

    // 2. If already connected to this user, do nothing
    if (socket != null && socket!.connected) return;

    _currentUserId = userId;

    socket = IO.io(serverUrl, 
      IO.OptionBuilder()
        .setTransports(['websocket'])
        .enableAutoConnect()
        .build()
    );

    socket!.onConnect((_) {
      print('Connected to Socket.io server as $userId');
      socket!.emit('join', userId);
    });

    // 3. Setup listeners only once
    socket!.off('message'); // Clear old listeners
    socket!.on('message', (data) {
      try {
        if (!_messageController.isClosed) {
          print('Received message: $data');
          final message = Message.fromMap(data, data['id'].toString());
          _messageController.add(message);
        }
      } catch (e) {
        print('Socket message delivery error: $e');
      }
    });

    socket!.off('typing');
    socket!.on('typing', (data) {
      if (!_typingController.isClosed) {
        _typingController.add(data);
      }
    });

    socket!.onDisconnect((_) => print('Disconnected from Socket.io server'));
  }

  void sendMessage(String receiverId, String senderId, String text, String chatId) {
    if (socket != null && socket!.connected) {
      socket!.emit('sendMessage', {
        'receiverId': receiverId,
        'senderId': senderId,
        'text': text,
        'chatId': chatId,
      });
    }
  }

  void sendTypingStatus(String recipientId, String senderId, bool isTyping) {
    if (socket != null && socket!.connected) {
      socket!.emit('typing', {
        'recipientId': recipientId,
        'senderId': senderId,
        'isTyping': isTyping,
      });
    }
  }

  void dispose() {
    // This is a global service, so we don't usually dispose it during app run
  }
}
