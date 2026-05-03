import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/message.dart';
import '../models/chat_room.dart';
import 'auth_service.dart';

final chatServiceProvider = Provider<ChatService>((ref) {
  return ChatService(ref);
});

class ChatService {
  final Ref _ref;
  final String _baseUrl = 'http://10.0.2.2:5005';

  ChatService(this._ref);

  Future<List<ChatRoom>> getUserChatRooms() async {
    // Correct way to get userId from the StateNotifierProvider
    final userId = _ref.read(authServiceProvider)?.uid;
    if (userId == null) return [];

    final response = await http.get(Uri.parse('$_baseUrl/api/chats?userId=$userId'));
    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((room) => ChatRoom.fromMap(room, room['id'].toString())).toList();
    }
    return [];
  }

  Future<String> createGroup(String title, List<String> memberIds) async {
    final currentUserId = _ref.read(authServiceProvider)?.uid;
    if (currentUserId == null) throw Exception('Not logged in');

    final userIds = [...memberIds, currentUserId];
    
    final response = await http.post(
      Uri.parse('$_baseUrl/api/chats/group'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': title,
        'userIds': userIds,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['id'].toString();
    } else {
      throw Exception('Failed to create group');
    }
  }

  Future<List<Message>> getMessages(String chatId) async {
    final response = await http.get(Uri.parse('$_baseUrl/api/chats/$chatId/messages'));
    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((msg) => Message.fromMap(msg, msg['id'].toString())).toList();
    }
    return [];
  }
}
