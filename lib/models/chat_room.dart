class ChatRoom {
  final String id;
  final bool isGroup;
  final String name;
  final String groupIcon;
  final List<String> participants;
  final String lastMessage;
  final DateTime timeSent;

  ChatRoom({
    required this.id,
    required this.isGroup,
    required this.name,
    required this.groupIcon,
    required this.participants,
    required this.lastMessage,
    required this.timeSent,
  });

  factory ChatRoom.fromMap(Map<String, dynamic> map, String id) {
    return ChatRoom(
      id: id,
      isGroup: map['is_group'] ?? false,
      name: map['title'] ?? '',
      groupIcon: map['groupIcon'] ?? '',
      participants: List<String>.from(map['participants'] ?? []),
      lastMessage: map['last_message'] ?? '',
      timeSent: map['last_message_time'] != null 
          ? DateTime.parse(map['last_message_time']) 
          : DateTime.now(),
    );
  }

  // Helper to get the name to display
  String getDisplayName(String currentUserId) {
    if (isGroup) return name;
    // For direct chats, return the other participant's ID
    final otherParticipant = participants.firstWhere(
      (id) => id != currentUserId,
      orElse: () => 'Unknown User',
    );
    return otherParticipant;
  }
}
