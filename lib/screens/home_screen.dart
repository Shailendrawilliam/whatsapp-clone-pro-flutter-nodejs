import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_room.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/socket_service.dart';
import 'chat_screen.dart';
import 'contacts_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<ChatRoom> _chatRooms = [];
  bool _isLoading = true;
  StreamSubscription? _socketSubscription;

  @override
  void initState() {
    super.initState();
    _loadChats();
    _initSocketListener();
  }

  void _initSocketListener() {
    // Listen for refresh events from the server
    final socketService = ref.read(socketServiceProvider);
    
    // We can't listen to the message stream directly for chat list updates easily 
    // because it only emits the Message object. 
    // So I added 'update_chat_list' to the server.
    
    socketService.socket?.on('update_chat_list', (_) {
      if (mounted) _loadChats();
    });
    
    // Also listen to the message stream as a backup
    _socketSubscription = socketService.messages.listen((_) {
      if (mounted) _loadChats();
    });
  }

  Future<void> _loadChats() async {
    try {
      final chats = await ref.read(chatServiceProvider).getUserChatRooms();
      if (mounted) {
        setState(() {
          _chatRooms = chats;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _socketSubscription?.cancel();
    ref.read(socketServiceProvider).socket?.off('update_chat_list');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('MyChat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Theme.of(context).colorScheme.primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF075E54)),
              accountName: Text('ID: ${currentUser?.uid ?? "Unknown"}', style: const TextStyle(fontWeight: FontWeight.bold)),
              accountEmail: Text('Mobile: ${currentUser?.mobile ?? "N/A"}'),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 40, color: Color(0xFF075E54)),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (context) => const ProfileScreen()));
              },
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout', style: TextStyle(color: Colors.red)),
              onTap: () async {
                await ref.read(authServiceProvider.notifier).signOut();
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : _chatRooms.isEmpty
              ? const Center(child: Text('No chats yet. Press the button below to start!'))
              : ListView.builder(
                  itemCount: _chatRooms.length,
                  itemBuilder: (context, index) {
                    final room = _chatRooms[index];
                    final currentUserId = currentUser?.uid;
                    
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: room.isGroup ? const Color(0xFF075E54) : Colors.grey,
                        child: Icon(room.isGroup ? Icons.group : Icons.person, color: Colors.white),
                      ),
                      title: Text(
                        room.getDisplayName(currentUser?.uid ?? ''), 
                        style: const TextStyle(fontWeight: FontWeight.bold)
                      ),
                      subtitle: Text(
                        room.lastMessage.isEmpty ? "Start chatting..." : room.lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: room.timeSent != null 
                        ? Text(
                            "${room.timeSent.hour}:${room.timeSent.minute.toString().padLeft(2, '0')}",
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          )
                        : null,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatScreen(
                              chatId: room.id,
                              chatName: room.getDisplayName(currentUser?.uid ?? ''),
                              isGroup: room.isGroup,
                              receiverId: room.participants.where((id) => id != currentUserId).isEmpty 
                                  ? null 
                                  : room.participants.firstWhere((id) => id != currentUserId),
                            ),
                          ),
                        ).then((_) => _loadChats()); // Refresh when coming back
                      },
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const ContactsScreen())).then((_) => _loadChats());
        },
        backgroundColor: const Color(0xFF25D366),
        child: const Icon(Icons.chat, color: Colors.white),
      ),
    );
  }
}
