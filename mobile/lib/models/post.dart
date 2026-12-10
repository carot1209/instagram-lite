import 'user.dart';

class PostModel {
  final int id;
  final int userId;
  final String imageUrl;
  final String caption;
  final String createdAt;
  final int likesCount;
  final int commentsCount;
  final bool isLiked;
  final bool isSaved;
  final UserModel author;

  const PostModel({
    required this.id,
    required this.userId,
    required this.imageUrl,
    required this.caption,
    required this.createdAt,
    required this.likesCount,
    required this.commentsCount,
    required this.isLiked,
    required this.isSaved,
    required this.author,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      imageUrl: (json['image_url'] ?? '') as String,
      caption: (json['caption'] ?? '') as String,
      createdAt: (json['created_at'] ?? '') as String,
      likesCount: (json['likes_count'] as num? ?? 0).toInt(),
      commentsCount: (json['comments_count'] as num? ?? 0).toInt(),
      isLiked: json['is_liked'] == true || json['is_liked'] == 1,
      isSaved: json['is_saved'] == true || json['is_saved'] == 1,
      author: UserModel.fromJson(json['author'] as Map<String, dynamic>),
    );
  }

  PostModel copyWith({
    int? likesCount,
    int? commentsCount,
    bool? isLiked,
    bool? isSaved,
  }) {
    return PostModel(
      id: id,
      userId: userId,
      imageUrl: imageUrl,
      caption: caption,
      createdAt: createdAt,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      author: author,
    );
  }
}

class CommentModel {
  final int id;
  final int postId;
  final String content;
  final String createdAt;
  final UserModel author;

  const CommentModel({
    required this.id,
    required this.postId,
    required this.content,
    required this.createdAt,
    required this.author,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      id: (json['id'] as num).toInt(),
      postId: (json['post_id'] as num).toInt(),
      content: (json['content'] ?? '') as String,
      createdAt: (json['created_at'] ?? '') as String,
      author: UserModel.fromJson(json['author'] as Map<String, dynamic>),
    );
  }
}
