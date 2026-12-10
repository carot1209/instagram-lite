import 'user.dart';

class MessageModel {
  final int id;
  final int senderId;
  final int receiverId;
  final String content;
  final String imageUrl;
  final bool isRead;
  final String createdAt;

  const MessageModel({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    this.imageUrl = '',
    required this.isRead,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: (json['id'] as num).toInt(),
      senderId: (json['sender_id'] as num).toInt(),
      receiverId: (json['receiver_id'] as num).toInt(),
      content: (json['content'] ?? '') as String,
      imageUrl: (json['image_url'] ?? '') as String,
      isRead: json['is_read'] == true || json['is_read'] == 1,
      createdAt: (json['created_at'] ?? '') as String,
    );
  }

  MessageModel copyWith({bool? isRead}) {
    return MessageModel(
      id: id,
      senderId: senderId,
      receiverId: receiverId,
      content: content,
      imageUrl: imageUrl,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

class ConversationModel {
  final UserModel peer;
  final String lastMessage;
  final int lastSenderId;
  final String lastMessageAt;
  final int unreadCount;

  const ConversationModel({
    required this.peer,
    required this.lastMessage,
    required this.lastSenderId,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      peer: UserModel.fromJson(json['peer'] as Map<String, dynamic>),
      lastMessage: (json['last_message'] ?? '') as String,
      lastSenderId: (json['last_sender_id'] as num? ?? 0).toInt(),
      lastMessageAt: (json['last_message_at'] ?? '') as String,
      unreadCount: (json['unread_count'] as num? ?? 0).toInt(),
    );
  }
}
