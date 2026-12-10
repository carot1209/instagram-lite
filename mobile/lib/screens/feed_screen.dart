import 'package:flutter/material.dart';
import '../models/post.dart';
import '../models/story.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/post_card.dart';
import '../widgets/stories_bar.dart';
import 'create_post_screen.dart';
import 'create_story_screen.dart';
import 'story_viewer_screen.dart';

class FeedScreen extends StatefulWidget {
  final ApiService api;
  final AuthService auth;
  final VoidCallback onOpenMessages;

  const FeedScreen({
    super.key,
    required this.api,
    required this.auth,
    required this.onOpenMessages,
  });

  @override
  State<FeedScreen> createState() => FeedScreenState();
}

class FeedScreenState extends State<FeedScreen> {
  List<PostModel> _posts = [];
  List<StoryGroup> _storyGroups = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final results = await Future.wait([
        widget.api.getFeed(),
        widget.api.getStories(),
      ]);
      if (mounted) {
        setState(() {
          _posts = results[0] as List<PostModel>;
          _storyGroups = results[1] as List<StoryGroup>;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleLike(int index) async {
    final post = _posts[index];
    final optimisticLiked = !post.isLiked;
    setState(() {
      _posts[index] = post.copyWith(
        isLiked: optimisticLiked,
        likesCount: post.likesCount + (optimisticLiked ? 1 : -1),
      );
    });
    try {
      final res = await widget.api.toggleLike(post.id);
      if (mounted) {
        setState(() {
          _posts[index] = _posts[index].copyWith(
            isLiked: res.liked,
            likesCount: res.likesCount,
          );
        });
      }
    } catch (_) {
      if (mounted) setState(() => _posts[index] = post);
    }
  }

  Future<void> _toggleSave(int index) async {
    final post = _posts[index];
    setState(() {
      _posts[index] = post.copyWith(isSaved: !post.isSaved);
    });
    try {
      final saved = await widget.api.toggleSave(post.id);
      if (mounted) {
        setState(() => _posts[index] = _posts[index].copyWith(isSaved: saved));
      }
    } catch (_) {
      if (mounted) setState(() => _posts[index] = post);
    }
  }

  void _openComments(int index) {
    final post = _posts[index];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => CommentsSheet(
        api: widget.api,
        postId: post.id,
        onCommentAdded: () {
          if (mounted) {
            setState(() {
              _posts[index] = _posts[index].copyWith(
                commentsCount: _posts[index].commentsCount + 1,
              );
            });
          }
        },
      ),
    );
  }

  Future<void> _openCreatePost() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePostScreen(
          api: widget.api,
          onPostCreated: () {
            Navigator.of(context).pop();
            refresh();
          },
        ),
      ),
    );
  }

  Future<void> _openCreateStory() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CreateStoryScreen(api: widget.api)),
    );
    if (created == true) {
      refresh();
    }
  }

  Future<void> _openStoryViewer(int groupIndex) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StoryViewerScreen(
          api: widget.api,
          storyGroups: _storyGroups,
          initialGroupIndex: groupIndex,
        ),
      ),
    );
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.currentUser!;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Instagram Lite',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, letterSpacing: -0.5),
        ),
        actions: [
          IconButton(
            tooltip: 'Đăng bài viết mới',
            icon: const Icon(Icons.add_box_outlined),
            onPressed: _openCreatePost,
          ),
          IconButton(
            tooltip: 'Tin nhắn trực tiếp',
            icon: const Icon(Icons.send_outlined),
            onPressed: widget.onOpenMessages,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Không thể tải bảng tin:\n$_error', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: refresh, child: const Text('Thử lại')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: refresh,
                  child: ListView.builder(
                    itemCount: _posts.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Column(
                          children: [
                            StoriesBar(
                              currentUser: user,
                              storyGroups: _storyGroups,
                              onAddStory: _openCreateStory,
                              onOpenStory: _openStoryViewer,
                            ),
                            const Divider(height: 1),
                          ],
                        );
                      }
                      final postIdx = index - 1;
                      return PostCard(
                        post: _posts[postIdx],
                        onLike: () => _toggleLike(postIdx),
                        onSave: () => _toggleSave(postIdx),
                        onComment: () => _openComments(postIdx),
                      );
                    },
                  ),
                ),
    );
  }
}
