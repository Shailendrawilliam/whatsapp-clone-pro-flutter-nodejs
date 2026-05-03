import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_user.dart';
import '../services/chat_service.dart';
import 'chat_screen.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  final List<ChatUser> availableUsers;

  const CreateGroupScreen({super.key, required this.availableUsers});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final Set<String> _selectedUserIds = {};
  final TextEditingController _nameController = TextEditingController();
  bool _isLoading = false;

  void _createGroup() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a group name')));
      return;
    }
    if (_selectedUserIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one member')));
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final chatService = ref.read(chatServiceProvider);
      final chatId = await chatService.createGroup(
        _nameController.text.trim(),
        _selectedUserIds.toList(),
      );

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              chatId: chatId,
              chatName: _nameController.text.trim(),
              isGroup: true,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to create group: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New Group', style: TextStyle(color: Colors.white)),
        backgroundColor: Theme.of(context).colorScheme.primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                hintText: 'Group Subject',
                border: UnderlineInputBorder(),
                prefixIcon: Icon(Icons.group),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Select Participants', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: widget.availableUsers.length,
              itemBuilder: (context, index) {
                final user = widget.availableUsers[index];
                final isSelected = _selectedUserIds.contains(user.uid);
                
                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage: user.photoUrl.isNotEmpty ? NetworkImage(user.photoUrl) : null,
                    child: user.photoUrl.isEmpty ? const Icon(Icons.person) : null,
                  ),
                  title: Text(user.name),
                  trailing: isSelected 
                      ? const Icon(Icons.check_circle, color: Color(0xFF075E54)) 
                      : const Icon(Icons.circle_outlined, color: Colors.grey),
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedUserIds.remove(user.uid);
                      } else {
                        _selectedUserIds.add(user.uid);
                      }
                    });
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _isLoading ? null : _createGroup,
        backgroundColor: const Color(0xFF25D366),
        child: _isLoading 
            ? const CircularProgressIndicator(color: Colors.white)
            : const Icon(Icons.arrow_forward, color: Colors.white),
      ),
    );
  }
}
