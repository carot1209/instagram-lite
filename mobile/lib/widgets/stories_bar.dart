import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../models/story.dart';
import '../models/user.dart';
import '../theme/app_theme.dart';

class StoriesBar extends StatelessWidget {
  final UserModel currentUser;
  final List<StoryGroup> storyGroups;
  final VoidCallback onAddStory;
  final void Function(int groupIndex) onOpenStory;

  const StoriesBar({
    super.key,
    required this.currentUser,
    required this.storyGroups,
    required this.onAddStory,
    required this.onOpenStory,
  });

  @override
  Widget build(BuildContext context) {
    final hasMyStory = storyGroups.any((g) => g.user.id == currentUser.id);
    final itemCount = hasMyStory ? storyGroups.length : storyGroups.length + 1;

    return SizedBox(
      height: 106,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          if (!hasMyStory && index == 0) {
            return _StoryAvatarTile(
              label: 'Tin của bạn',
              avatarUrl: currentUser.avatarUrl,
              hasRing: false,
              showAddBadge: true,
              onTap: onAddStory,
            );
          }

          final groupIdx = hasMyStory ? index : index - 1;
          final group = storyGroups[groupIdx];
          final isMe = group.user.id == currentUser.id;

          return _StoryAvatarTile(
            label: isMe ? 'Tin của bạn' : group.user.username,
            avatarUrl: group.user.avatarUrl,
            hasRing: true,
            isUnseen: group.hasUnseen,
            showAddBadge: isMe,
            onTap: () => onOpenStory(groupIdx),
            onAddTap: isMe ? onAddStory : null,
          );
        },
      ),
    );
  }
}

class _StoryAvatarTile extends StatelessWidget {
  final String label;
  final String avatarUrl;
  final bool hasRing;
  final bool isUnseen;
  final bool showAddBadge;
  final VoidCallback onTap;
  final VoidCallback? onAddTap;

  const _StoryAvatarTile({
    required this.label,
    required this.avatarUrl,
    required this.hasRing,
    this.isUnseen = true,
    this.showAddBadge = false,
    required this.onTap,
    this.onAddTap,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConfig.resolveMediaUrl(avatarUrl);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            Stack(
              children: [
                Container(
                  width: 66,
                  height: 66,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: hasRing && isUnseen ? AppTheme.storyGradient : null,
                    border: hasRing && !isUnseen
                        ? Border.all(color: Colors.grey.shade300, width: 2)
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: resolved.isNotEmpty ? NetworkImage(resolved) : null,
                      child: resolved.isEmpty ? const Icon(Icons.person, color: Colors.grey) : null,
                    ),
                  ),
                ),
                if (showAddBadge)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: onAddTap ?? onTap,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.add, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
