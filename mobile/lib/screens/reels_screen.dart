import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../config/api_config.dart';
import '../models/reel.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/comments_sheet.dart';

class ReelsScreen extends StatefulWidget {
  final ApiService api;
  const ReelsScreen({super.key, required this.api});

  @override
  State<ReelsScreen> createState() => ReelsScreenState();
}

class ReelsScreenState extends State<ReelsScreen> {
  List<ReelModel> _reels = [];
  bool _loading = true;
  bool _muted = false;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await widget.api.getReels();
      if (mounted) {
        setState(() {
          _reels = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _uploadReel() async {
    final picker = ImagePicker();
    final video = await picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 30),
    );
    if (video == null || !mounted) return;

    final captionCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Đăng Reel mới'),
        content: TextField(
          controller: captionCtrl,
          decoration: const InputDecoration(hintText: 'Viết chú thích cho Reel...'),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Đăng')),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đang tải Reel lên...')));
    try {
      await widget.api.createReel(video: video, caption: captionCtrl.text.trim());
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã đăng Reel thành công!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _toggleLike(int index) async {
    final reel = _reels[index];
    final nextLiked = !reel.isLiked;
    setState(() {
      _reels[index] = reel.copyWith(
        isLiked: nextLiked,
        likesCount: reel.likesCount + (nextLiked ? 1 : -1),
      );
    });
    try {
      final res = await widget.api.toggleReelLike(reel.id);
      if (mounted) {
        setState(() {
          _reels[index] = _reels[index].copyWith(isLiked: res.liked, likesCount: res.likesCount);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _reels[index] = reel);
    }
  }

  void _openComments(int index) {
    final reel = _reels[index];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => CommentsSheet(
        api: widget.api,
        postId: reel.id,
        isReel: true,
        onCommentAdded: () {
          if (mounted) {
            setState(() {
              _reels[index] = _reels[index].copyWith(commentsCount: _reels[index].commentsCount + 1);
            });
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _reels.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.video_collection_outlined, size: 56, color: Colors.white54),
                      const SizedBox(height: 12),
                      const Text('Chưa có Reel nào', style: TextStyle(color: Colors.white)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _uploadReel,
                        icon: const Icon(Icons.video_call_outlined),
                        label: const Text('Đăng Reel đầu tiên'),
                      ),
                    ],
                  ),
                )
              : Stack(
                  children: [
                    PageView.builder(
                      scrollDirection: Axis.vertical,
                      itemCount: _reels.length,
                      onPageChanged: (i) => setState(() => _activeIndex = i),
                      itemBuilder: (context, index) {
                        return _ReelPageItem(
                          reel: _reels[index],
                          isActive: index == _activeIndex,
                          muted: _muted,
                          onToggleMute: () => setState(() => _muted = !_muted),
                          onLike: () => _toggleLike(index),
                          onComment: () => _openComments(index),
                        );
                      },
                    ),
                    // Top overlay header
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            const Text(
                              'Reels',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Đăng Reel mới',
                              icon: const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 26),
                              onPressed: _uploadReel,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _ReelPageItem extends StatefulWidget {
  final ReelModel reel;
  final bool isActive;
  final bool muted;
  final VoidCallback onToggleMute;
  final VoidCallback onLike;
  final VoidCallback onComment;

  const _ReelPageItem({
    required this.reel,
    required this.isActive,
    required this.muted,
    required this.onToggleMute,
    required this.onLike,
    required this.onComment,
  });

  @override
  State<_ReelPageItem> createState() => _ReelPageItemState();
}

class _ReelPageItemState extends State<_ReelPageItem> {
  VideoPlayerController? _controller;
  bool _videoReady = false;
  bool _paused = false;
  bool _showHeart = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void didUpdateWidget(covariant _ReelPageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller != null && _videoReady) {
      _controller!.setVolume(widget.muted ? 0 : 1);
      if (widget.isActive && !_paused) {
        _controller!.play();
      } else {
        _controller!.pause();
      }
    }
  }

  Future<void> _initVideo() async {
    final url = ApiConfig.resolveMediaUrl(widget.reel.videoUrl);
    if (url.isEmpty) return;
    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(url));
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(widget.muted ? 0 : 1);
      if (widget.isActive) await ctrl.play();
      if (mounted) {
        setState(() {
          _controller = ctrl;
          _videoReady = true;
        });
      } else {
        ctrl.dispose();
      }
    } catch (_) {
      // Fallback to poster preview cleanly
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (_controller != null && _videoReady) {
      setState(() {
        _paused = !_paused;
        _paused ? _controller!.pause() : _controller!.play();
      });
    } else {
      widget.onToggleMute();
    }
  }

  void _handleDoubleTap() {
    if (!widget.reel.isLiked) widget.onLike();
    setState(() => _showHeart = true);
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _showHeart = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reel = widget.reel;
    final posterUrl = ApiConfig.resolveMediaUrl(reel.posterUrl);
    final avatarUrl = ApiConfig.resolveMediaUrl(reel.author.avatarUrl);

    return GestureDetector(
      onTap: _handleTap,
      onDoubleTap: _handleDoubleTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_videoReady && _controller != null)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _controller!.value.size.width,
                height: _controller!.value.size.height,
                child: VideoPlayer(_controller!),
              ),
            )
          else if (posterUrl.isNotEmpty)
            Image.network(posterUrl, fit: BoxFit.cover)
          else
            Container(color: Colors.grey.shade900),

          // Bottom readability gradient
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.25),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),

          if (_paused)
            const Center(
              child: Icon(Icons.play_arrow_rounded, color: Colors.white70, size: 78),
            ),

          AnimatedOpacity(
            opacity: _showHeart ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: const Center(
              child: Icon(Icons.favorite, color: Colors.white, size: 92),
            ),
          ),

          // Right action column
          Positioned(
            right: 12,
            bottom: 24,
            child: Column(
              children: [
                _ReelActionBtn(
                  icon: reel.isLiked ? Icons.favorite : Icons.favorite_border,
                  color: reel.isLiked ? AppTheme.danger : Colors.white,
                  label: '${reel.likesCount}',
                  onTap: widget.onLike,
                ),
                const SizedBox(height: 18),
                _ReelActionBtn(
                  icon: Icons.mode_comment_outlined,
                  label: '${reel.commentsCount}',
                  onTap: widget.onComment,
                ),
                const SizedBox(height: 18),
                _ReelActionBtn(
                  icon: widget.muted ? Icons.volume_off : Icons.volume_up,
                  label: widget.muted ? 'Tắt tiếng' : 'Âm thanh',
                  onTap: widget.onToggleMute,
                ),
              ],
            ),
          ),

          // Bottom-left author & caption
          Positioned(
            left: 16,
            right: 84,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                      child: avatarUrl.isEmpty ? const Icon(Icons.person, size: 18) : null,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      reel.author.username,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                if (reel.caption.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    reel.caption,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.3),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.music_note, color: Colors.white70, size: 15),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        reel.audioTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReelActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _ReelActionBtn({
    required this.icon,
    this.color = Colors.white,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
