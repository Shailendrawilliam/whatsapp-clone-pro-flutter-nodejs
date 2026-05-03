class Message {
  final String id;
  final String senderId;
  final String text;
  final DateTime timeSent;
  final int status; // 0=sent, 1=delivered, 2=read

  Message({
    required this.id,
    required this.senderId,
    required this.text,
    required this.timeSent,
    this.status = 0,
  });

  factory Message.fromMap(Map<String, dynamic> map, String id) {
    return Message(
      id: id,
      senderId: map['sender_id'] ?? '',
      text: map['content'] ?? '',
      timeSent: map['created_at'] != null 
          ? DateTime.parse(map['created_at']) 
          : DateTime.now(),
      status: map['status'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sender_id': senderId,
      'content': text,
      'created_at': timeSent.toIso8601String(),
      'status': status,
    };
  }
}
