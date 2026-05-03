import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_room.dart';
import '../services/chat_service.dart';

class ForwardMessageScreen extends ConsumerStatefulWidget {
  final String text;

  const ForwardMessageScreen({super.key, required this.text});

  @override
  ConsumerState<ForwardMessageScreen> createState() => _ForwardMessageScreenState();
}

class _ForwardMessageScreenState extends ConsumerState<ForwardMessageScreen> {
  @override
  Widget build(BuildContext context) {
    final chatService = ref.watch(chatServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Forward to...', style: TextStyle(color: Colors.white)),
        backgroundColor: Theme.of(context).colorScheme.primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<List<ChatRoom>>(
        stream: chatService.getUserChatRooms(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final chatRooms = snapshot.data ?? [];

          if (chatRooms.isEmpty) {
            return const Center(child: Text('No active chats to forward to.'));
          }

          return ListView.builder(
            itemCount: chatRooms.length,
            itemBuilder: (context, index) {
              final room = chatRooms[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: room.isGroup ? const Color(0xFF075E54) : Colors.grey,
                  backgroundImage: !room.isGroup && room.groupIcon.isNotEmpty ? NetworkImage(room.groupIcon) : null,
                  child: room.isGroup ? const Icon(Icons.group, color: Colors.white) : const Icon(Icons.person, color: Colors.white),
                ),
                title: Text(room.isGroup ? room.name : '1-on-1 Chat', style: const TextStyle(fontWeight: FontWeight.bold)),
                trailing: IconButton(
                  icon: const Icon(Icons.send, color: Color(0xFF075E54)),
                  onPressed: () async {
                    try {
                      await chatService.sendMessage(
                        chatId: room.id,
                        text: widget.text,
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message forwarded!')));
                        Navigator.pop(context);
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to forward: $e')));
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
