import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:audioplayers/audioplayers.dart';

import '../models/message.dart';
import '../services/chat_service.dart';
import '../services/auth_service.dart';
import '../services/socket_service.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String chatId;
  final String chatName;
  final bool isGroup;
  final String? receiverId;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.chatName,
    required this.isGroup,
    this.receiverId,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final List<Message> _messages = [];
  StreamSubscription? _socketSubscription;
  
  bool _isOnline = false;
  bool _isReceiverTyping = false;

  @override
  void initState() {
    super.initState();
    _initSocket();
    _loadMessages();
  }

  void _initSocket() {
    final userId = ref.read(authServiceProvider)?.uid;
    if (userId != null) {
      final socketService = ref.read(socketServiceProvider);
      socketService.connect(userId, 'http://10.0.2.2:5005');
      
      _socketSubscription = socketService.messages.listen((message) {
        if (mounted) {
          setState(() {
            _messages.insert(0, message);
          });
        }
      });

      // Listen for typing status
      socketService.typingStatus.listen((data) {
        if (mounted && data['senderId'] == widget.receiverId) {
          setState(() {
            _isReceiverTyping = data['isTyping'];
          });
        }
      });

      // Listen for online/offline status
      socketService.socket?.on('user_status', (data) {
        if (mounted && data['userId'] == widget.receiverId) {
          setState(() {
            _isOnline = data['isOnline'];
          });
        }
      });
    }
  }

  void _loadMessages() async {
    if (widget.chatId != 'new') {
      final messages = await ref.read(chatServiceProvider).getMessages(widget.chatId);
      if (mounted) {
        setState(() {
          _messages.addAll(messages);
        });
      }
    }
  }

  @override
  void dispose() {
    _socketSubscription?.cancel(); // Cancel subscription but keep socket alive
    _messageController.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    
    final currentUserId = ref.read(authServiceProvider)?.uid;
    if (currentUserId == null || widget.receiverId == null) return;

    ref.read(socketServiceProvider).sendMessage(
      widget.receiverId!,
      currentUserId,
      text,
      widget.chatId,
    );
    
    _messageController.clear();
  }

  void _onMessageChanged(String value) {
    final currentUserId = ref.read(authServiceProvider)?.uid;
    if (currentUserId != null && widget.receiverId != null) {
      ref.read(socketServiceProvider).sendTypingStatus(
        widget.receiverId!,
        currentUserId,
        value.isNotEmpty,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(authServiceProvider)?.uid;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.chatName, style: const TextStyle(color: Colors.white, fontSize: 16)),
            Text(
              _isReceiverTyping 
                ? 'typing...' 
                : (_isOnline ? 'Online' : 'Offline'), 
              style: TextStyle(
                color: _isReceiverTyping ? Colors.yellowAccent : (_isOnline ? Colors.greenAccent : Colors.white70), 
                fontSize: 12,
                fontWeight: _isReceiverTyping ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              reverse: true,
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                final isMe = message.senderId == currentUserId;
                
                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(
                      color: isMe ? const Color(0xFFDCF8C6) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(message.text, style: const TextStyle(fontSize: 16)),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              DateFormat('HH:mm').format(message.timeSent),
                              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                            ),
                            if (isMe) ...[
                              const SizedBox(width: 4),
                              Icon(
                                message.status >= 1 ? Icons.done_all : Icons.done,
                                size: 14,
                                color: message.status == 2 ? Colors.blue : Colors.grey[600],
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    onChanged: _onMessageChanged,
                    decoration: const InputDecoration(
                      hintText: 'Message',
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(25))),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Color(0xFF075E54)),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
