import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/ws_service.dart';
import 'conversations_screen.dart';
import 'feed_screen.dart';
import 'profile_screen.dart';
import 'reels_screen.dart';

class HomeShell extends StatefulWidget {
  final ApiService api;
  final AuthService auth;
  final WsService ws;

  const HomeShell({
    super.key,
    required this.api,
    required this.auth,
    required this.ws,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _feedKey = GlobalKey<FeedScreenState>();
  final _reelsKey = GlobalKey<ReelsScreenState>();
  final _profileKey = GlobalKey<ProfileScreenState>();

  @override
  Widget build(BuildContext context) {
    final isReelsTab = _index == 1;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          FeedScreen(
            key: _feedKey,
            api: widget.api,
            auth: widget.auth,
            onOpenMessages: () => setState(() => _index = 2),
          ),
          ReelsScreen(
            key: _reelsKey,
            api: widget.api,
          ),
          ConversationsScreen(
            api: widget.api,
            auth: widget.auth,
            ws: widget.ws,
          ),
          ProfileScreen(
            key: _profileKey,
            api: widget.api,
            auth: widget.auth,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 62,
        backgroundColor: isReelsTab ? Colors.black : Colors.white,
        indicatorColor: isReelsTab ? Colors.white24 : Colors.black12,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() => _index = i);
          if (i == 0) _feedKey.currentState?.refresh();
          if (i == 1) _reelsKey.currentState?.refresh();
          if (i == 3) _profileKey.currentState?.refresh();
        },
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: isReelsTab ? Colors.white70 : null),
            selectedIcon: Icon(Icons.home, color: isReelsTab ? Colors.white : null),
            label: 'Feed',
          ),
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline, color: isReelsTab ? Colors.white70 : null),
            selectedIcon: Icon(Icons.play_circle_filled, color: isReelsTab ? Colors.white : null),
            label: 'Reels',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline, color: isReelsTab ? Colors.white70 : null),
            selectedIcon: Icon(Icons.chat_bubble, color: isReelsTab ? Colors.white : null),
            label: 'DM',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline, color: isReelsTab ? Colors.white70 : null),
            selectedIcon: Icon(Icons.person, color: isReelsTab ? Colors.white : null),
            label: 'Cá nhân',
          ),
        ],
      ),
    );
  }
}
