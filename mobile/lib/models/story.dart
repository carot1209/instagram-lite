import 'user.dart';

class StoryItem {
  final int id;
  final int userId;
  final String imageUrl;
  final String caption;
  final String createdAt;
  final String expiresAt;
  final bool isViewed;

  const StoryItem({
    required this.id,
    required this.userId,
    required this.imageUrl,
    required this.caption,
    required this.createdAt,
    required this.expiresAt,
    required this.isViewed,
  });

  factory StoryItem.fromJson(Map<String, dynamic> json) {
    return StoryItem(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      imageUrl: (json['image_url'] ?? '') as String,
      caption: (json['caption'] ?? '') as String,
      createdAt: (json['created_at'] ?? '') as String,
      expiresAt: (json['expires_at'] ?? '') as String,
      isViewed: json['is_viewed'] == true || json['is_viewed'] == 1,
    );
  }
}

class StoryGroup {
  final UserModel user;
  final bool hasUnseen;
  final List<StoryItem> stories;

  const StoryGroup({
    required this.user,
    required this.hasUnseen,
    required this.stories,
  });

  factory StoryGroup.fromJson(Map<String, dynamic> json) {
    final list = (json['stories'] as List<dynamic>? ?? [])
        .map((e) => StoryItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return StoryGroup(
      user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
      hasUnseen: json['has_unseen'] == true,
      stories: list,
    );
  }
}
