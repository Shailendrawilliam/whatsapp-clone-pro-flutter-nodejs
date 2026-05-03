class ChatUser {
  final String uid;
  final String email;
  final String name;
  final String photoUrl;
  final bool isOnline;
  final DateTime lastSeen;

  ChatUser({
    required this.uid,
    required this.email,
    required this.name,
    required this.photoUrl,
    required this.isOnline,
    required this.lastSeen,
  });

  factory ChatUser.fromMap(Map<String, dynamic> map) {
    return ChatUser(
      uid: map['loginid'] ?? map['uid'] ?? '',
      email: map['email'] ?? '',
      name: (map['loginid'] ?? map['name'] ?? '').toString(),
      photoUrl: map['photoUrl'] ?? '',
      isOnline: map['is_online'] ?? false,
      lastSeen: map['last_seen'] != null 
          ? DateTime.parse(map['last_seen']) 
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'is_online': isOnline,
      'last_seen': lastSeen.toIso8601String(),
    };
  }
}
