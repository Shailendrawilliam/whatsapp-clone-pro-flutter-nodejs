import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import '../models/chat_room.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';

class GroupInfoScreen extends ConsumerStatefulWidget {
  final String chatId;

  const GroupInfoScreen({super.key, required this.chatId});

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _isUploadingImage = false;

  Future<void> _updateGroupName(String currentName) async {
    _nameController.text = currentName;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter new group name'),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Group Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              if (_nameController.text.trim().isNotEmpty) {
                await ref.read(chatServiceProvider).updateGroupName(widget.chatId, _nameController.text.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadGroupIcon() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);

    if (pickedFile != null) {
      setState(() => _isUploadingImage = true);
      try {
        var request = http.MultipartRequest('POST', Uri.parse('https://dodgio.in/upload.php'));
        request.files.add(await http.MultipartFile.fromPath('media', pickedFile.path));
        var response = await request.send();
        
        if (response.statusCode == 200) {
          final responseData = await response.stream.bytesToString();
          final data = json.decode(responseData);
          if (data['success']) {
            await ref.read(chatServiceProvider).updateGroupIcon(widget.chatId, data['url']);
          }
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update icon: $e')));
      } finally {
        if (mounted) setState(() => _isUploadingImage = false);
      }
    }
  }

  void _showAddMemberSheet(List<String> currentParticipants) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          expand: false,
          builder: (context, scrollController) {
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                
                final users = snapshot.data!.docs.where((doc) {
                  return !currentParticipants.contains(doc.id);
                }).toList();

                if (users.isEmpty) {
                  return const Center(child: Text('No new users to add.'));
                }

                return ListView.builder(
                  controller: scrollController,
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final userData = users[index].data() as Map<String, dynamic>;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: userData['photoUrl'] != null && userData['photoUrl'].isNotEmpty 
                          ? NetworkImage(userData['photoUrl']) : null,
                        child: (userData['photoUrl'] == null || userData['photoUrl'].isEmpty) ? const Icon(Icons.person) : null,
                      ),
                      title: Text(userData['name'] ?? 'Unknown'),
                      subtitle: Text(userData['email'] ?? ''),
                      trailing: const Icon(Icons.add_circle, color: Color(0xFF25D366)),
                      onTap: () async {
                        Navigator.pop(context);
                        await ref.read(chatServiceProvider).addParticipantToGroup(widget.chatId, users[index].id);
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.read(authServiceProvider).currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Group Info'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('chats').doc(widget.chatId).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final groupName = data['name'] ?? 'Group Chat';
          final groupIcon = data['groupIcon'] ?? '';
          final participants = List<String>.from(data['participants'] ?? []);

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 24),
                // Group Icon
                GestureDetector(
                  onTap: _pickAndUploadGroupIcon,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 60,
                        backgroundColor: const Color(0xFF075E54),
                        backgroundImage: groupIcon.isNotEmpty ? NetworkImage(groupIcon) : null,
                        child: _isUploadingImage 
                          ? const CircularProgressIndicator(color: Colors.white)
                          : (groupIcon.isEmpty ? const Icon(Icons.group, size: 60, color: Colors.white) : null),
                      ),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(color: Color(0xFF25D366), shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Group Name
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(groupName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.grey),
                      onPressed: () => _updateGroupName(groupName),
                    ),
                  ],
                ),
                Text('${participants.length} participants', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 24),
                const Divider(thickness: 8, color: Color(0xFFF2F2F2)),
                
                // Add Member Button
                ListTile(
                  leading: const CircleAvatar(backgroundColor: Color(0xFF25D366), child: Icon(Icons.person_add, color: Colors.white)),
                  title: const Text('Add members', style: TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () => _showAddMemberSheet(participants),
                ),
                const Divider(),
                
                // Participants List
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: participants.length,
                  itemBuilder: (context, index) {
                    final userId = participants[index];
                    return FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance.collection('users').doc(userId).get(),
                      builder: (context, userSnapshot) {
                        if (!userSnapshot.hasData) return const ListTile(title: Text('Loading...'));
                        final userData = userSnapshot.data?.data() as Map<String, dynamic>?;
                        final name = userData?['name'] ?? 'Unknown User';
                        final photoUrl = userData?['photoUrl'];

                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: photoUrl != null && photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                            child: (photoUrl == null || photoUrl.isEmpty) ? const Icon(Icons.person) : null,
                          ),
                          title: Text(userId == currentUserId ? 'You' : name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: userData?['email'] != null ? Text(userData!['email']) : null,
                          trailing: (userId != currentUserId) ? IconButton(
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                            onPressed: () async {
                              await ref.read(chatServiceProvider).removeParticipantFromGroup(widget.chatId, userId);
                            },
                          ) : null,
                        );
                      },
                    );
                  },
                ),
                const Divider(thickness: 8, color: Color(0xFFF2F2F2)),
                
                // Leave Group
                ListTile(
                  leading: const Icon(Icons.exit_to_app, color: Colors.red),
                  title: const Text('Exit group', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  onTap: () async {
                    if (currentUserId != null) {
                      await ref.read(chatServiceProvider).removeParticipantFromGroup(widget.chatId, currentUserId);
                      if (mounted) {
                        Navigator.pop(context); // Go back to chat
                        Navigator.pop(context); // Go back to home
                      }
                    }
                  },
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }
}
