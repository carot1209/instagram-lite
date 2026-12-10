import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../models/post.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  final ApiService api;
  final AuthService auth;

  const ProfileScreen({
    super.key,
    required this.api,
    required this.auth,
  });

  @override
  State<ProfileScreen> createState() => ProfileScreenState();
}

class ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<PostModel> _myPosts = [];
  List<PostModel> _savedPosts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    refresh();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final user = widget.auth.currentUser;
    if (user == null) return;
    try {
      final profileFuture = widget.api.getUserProfile(user.id);
      final savedFuture = widget.api.getSavedPosts();
      final profile = await profileFuture;
      final saved = await savedFuture;
      if (mounted) {
        setState(() {
          _myPosts = profile.posts;
          _savedPosts = saved;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.currentUser!;
    final avatar = ApiConfig.resolveMediaUrl(user.avatarUrl);

    return Scaffold(
      appBar: AppBar(
        title: Text(user.username, style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout),
            onPressed: () => widget.auth.logout(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 38,
                  backgroundColor: Colors.grey.shade200,
                  backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                  child: avatar.isEmpty ? const Icon(Icons.person, size: 36) : null,
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _StatCol(count: _myPosts.length, label: 'Bài viết'),
                      _StatCol(count: _savedPosts.length, label: 'Đã lưu'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (user.fullName.isNotEmpty)
                    Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (user.bio.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(user.bio, style: const TextStyle(color: AppTheme.subtleText)),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TabBar(
            controller: _tabController,
            indicatorColor: Colors.black,
            labelColor: Colors.black,
            unselectedLabelColor: Colors.grey,
            tabs: const [
              Tab(icon: Icon(Icons.grid_on)),
              Tab(icon: Icon(Icons.bookmark_border)),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _PostsGrid(posts: _myPosts, emptyText: 'Bạn chưa đăng bài viết nào'),
                      _PostsGrid(posts: _savedPosts, emptyText: 'Chưa có bài viết đã lưu'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  final int count;
  final String label;
  const _StatCol({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('$count', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.subtleText)),
      ],
    );
  }
}

class _PostsGrid extends StatelessWidget {
  final List<PostModel> posts;
  final String emptyText;
  const _PostsGrid({required this.posts, required this.emptyText});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return Center(child: Text(emptyText, style: const TextStyle(color: AppTheme.subtleText)));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
      ),
      itemCount: posts.length,
      itemBuilder: (context, i) {
        final url = ApiConfig.resolveMediaUrl(posts[i].imageUrl);
        return Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: Colors.grey.shade200,
            child: const Icon(Icons.broken_image_outlined, color: Colors.grey),
          ),
        );
      },
    );
  }
}
