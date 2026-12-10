import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../models/post.dart';
import '../theme/app_theme.dart';

class PostCard extends StatefulWidget {
  final PostModel post;
  final VoidCallback onLike;
  final VoidCallback onSave;
  final VoidCallback onComment;
  final VoidCallback? onAuthorTap;

  const PostCard({
    super.key,
    required this.post,
    required this.onLike,
    required this.onSave,
    required this.onComment,
    this.onAuthorTap,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _showHeartOverlay = false;

  void _handleDoubleTap() {
    if (!widget.post.isLiked) {
      widget.onLike();
    }
    setState(() => _showHeartOverlay = true);
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showHeartOverlay = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final avatarUrl = ApiConfig.resolveMediaUrl(post.author.avatarUrl);
    final imageUrl = ApiConfig.resolveMediaUrl(post.imageUrl);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              GestureDetector(
                onTap: widget.onAuthorTap,
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.grey.shade200,
                  backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                  child: avatarUrl.isEmpty ? const Icon(Icons.person, size: 18) : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: widget.onAuthorTap,
                  child: Text(
                    post.author.username,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_horiz, size: 20),
                onPressed: () {},
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),

        // Image with double-tap to like
        GestureDetector(
          onDoubleTap: _handleDoubleTap,
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  color: Colors.grey.shade100,
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_outlined, size: 48, color: Colors.grey),
                    ),
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                    },
                  ),
                ),
                AnimatedOpacity(
                  opacity: _showHeartOverlay ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: const Center(
                    child: Icon(Icons.favorite, color: Colors.white, size: 88),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Action buttons
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
              IconButton(
                onPressed: widget.onLike,
                icon: Icon(
                  post.isLiked ? Icons.favorite : Icons.favorite_border,
                  color: post.isLiked ? AppTheme.danger : Colors.black,
                  size: 26,
                ),
              ),
              IconButton(
                onPressed: widget.onComment,
                icon: const Icon(Icons.mode_comment_outlined, size: 24),
              ),
              const Spacer(),
              IconButton(
                onPressed: widget.onSave,
                icon: Icon(
                  post.isSaved ? Icons.bookmark : Icons.bookmark_border,
                  color: Colors.black,
                  size: 26,
                ),
              ),
            ],
          ),
        ),

        // Likes count
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            '${post.likesCount} lượt thích',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
        ),

        // Caption
        if (post.caption.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: RichText(
              text: TextSpan(
                style: const TextStyle(color: Colors.black, fontSize: 13.5, height: 1.3),
                children: [
                  TextSpan(
                    text: '${post.author.username} ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: post.caption),
                ],
              ),
            ),
          ),

        // View comments trigger
        if (post.commentsCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: GestureDetector(
              onTap: widget.onComment,
              child: Text(
                'Xem tất cả ${post.commentsCount} bình luận',
                style: const TextStyle(color: AppTheme.subtleText, fontSize: 13),
              ),
            ),
          ),

        const SizedBox(height: 12),
        const Divider(height: 1),
      ],
    );
  }
}
