import 'user.dart';

class ReelModel {
  final int id;
  final int userId;
  final String videoUrl;
  final String posterUrl;
  final String caption;
  final String audioTitle;
  final int durationSec;
  final String createdAt;
  final int likesCount;
  final int commentsCount;
  final bool isLiked;
  final UserModel author;

  const ReelModel({
    required this.id,
    required this.userId,
    required this.videoUrl,
    required this.posterUrl,
    required this.caption,
    required this.audioTitle,
    required this.durationSec,
    required this.createdAt,
    required this.likesCount,
    required this.commentsCount,
    required this.isLiked,
    required this.author,
  });

  factory ReelModel.fromJson(Map<String, dynamic> json) {
    return ReelModel(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      videoUrl: (json['video_url'] ?? '') as String,
      posterUrl: (json['poster_url'] ?? '') as String,
      caption: (json['caption'] ?? '') as String,
      audioTitle: (json['audio_title'] ?? 'Original Audio') as String,
      durationSec: (json['duration_sec'] as num? ?? 15).toInt(),
      createdAt: (json['created_at'] ?? '') as String,
      likesCount: (json['likes_count'] as num? ?? 0).toInt(),
      commentsCount: (json['comments_count'] as num? ?? 0).toInt(),
      isLiked: json['is_liked'] == true || json['is_liked'] == 1,
      author: UserModel.fromJson(json['author'] as Map<String, dynamic>),
    );
  }

  ReelModel copyWith({int? likesCount, int? commentsCount, bool? isLiked}) {
    return ReelModel(
      id: id,
      userId: userId,
      videoUrl: videoUrl,
      posterUrl: posterUrl,
      caption: caption,
      audioTitle: audioTitle,
      durationSec: durationSec,
      createdAt: createdAt,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      author: author,
    );
  }
}
