import 'dart:async';
import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../models/story.dart';
import '../services/api_service.dart';

class StoryViewerScreen extends StatefulWidget {
  final ApiService api;
  final List<StoryGroup> storyGroups;
  final int initialGroupIndex;

  const StoryViewerScreen({
    super.key,
    required this.api,
    required this.storyGroups,
    required this.initialGroupIndex,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> {
  late int _groupIndex;
  int _storyIndex = 0;
  Timer? _timer;
  double _progress = 0;

  static const _storyDurationMs = 5000;
  static const _tickMs = 50;

  @override
  void initState() {
    super.initState();
    _groupIndex = widget.initialGroupIndex;
    _startStory();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  StoryGroup get _currentGroup => widget.storyGroups[_groupIndex];
  StoryItem get _currentStory => _currentGroup.stories[_storyIndex];

  void _startStory() {
    _timer?.cancel();
    _progress = 0;
    widget.api.viewStory(_currentStory.id).catchError((_) {});

    _timer = Timer.periodic(const Duration(milliseconds: _tickMs), (t) {
      if (!mounted) return;
      setState(() {
        _progress += _tickMs / _storyDurationMs;
      });
      if (_progress >= 1.0) {
        _nextStory();
      }
    });
  }

  void _nextStory() {
    if (_storyIndex + 1 < _currentGroup.stories.length) {
      setState(() => _storyIndex++);
      _startStory();
    } else if (_groupIndex + 1 < widget.storyGroups.length) {
      setState(() {
        _groupIndex++;
        _storyIndex = 0;
      });
      _startStory();
    } else {
      _timer?.cancel();
      Navigator.of(context).pop();
    }
  }

  void _prevStory() {
    if (_storyIndex > 0) {
      setState(() => _storyIndex--);
      _startStory();
    } else if (_groupIndex > 0) {
      setState(() {
        _groupIndex--;
        _storyIndex = widget.storyGroups[_groupIndex].stories.length - 1;
      });
      _startStory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = _currentGroup;
    final story = _currentStory;
    final avatarUrl = ApiConfig.resolveMediaUrl(group.user.avatarUrl);
    final imageUrl = ApiConfig.resolveMediaUrl(story.imageUrl);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final width = MediaQuery.of(context).size.width;
            if (details.globalPosition.dx < width * 0.35) {
              _prevStory();
            } else {
              _nextStory();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image, color: Colors.white54, size: 56),
                ),
              ),
              // Top gradient scrim
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 24),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black54, Colors.transparent],
                    ),
                  ),
                  child: Column(
                    children: [
                      // Progress bars
                      Row(
                        children: List.generate(group.stories.length, (i) {
                          final val = i < _storyIndex
                              ? 1.0
                              : (i == _storyIndex ? _progress.clamp(0.0, 1.0) : 0.0);
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: LinearProgressIndicator(
                                value: val,
                                minHeight: 2.5,
                                backgroundColor: Colors.white38,
                                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            group.user.username,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('24h', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Caption at bottom
              if (story.caption.isNotEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 28,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      story.caption,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
