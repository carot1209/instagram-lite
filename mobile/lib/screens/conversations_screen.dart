import 'dart:async';
import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../models/message.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/ws_service.dart';
import '../theme/app_theme.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  final ApiService api;
  final AuthService auth;
  final WsService ws;

  const ConversationsScreen({
    super.key,
    required this.api,
    required this.auth,
    required this.ws,
  });

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  List<ConversationModel> _conversations = [];
  bool _loading = true;
  StreamSubscription<MessageModel>? _wsSub;

  @override
  void initState() {
    super.initState();
    _load();
    _wsSub = widget.ws.onMessage.listen((_) => _load());
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await widget.api.getConversations();
      if (mounted) {
        setState(() {
          _conversations = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openNewChatSheet() async {
    final users = await widget.api.listUsers();
    final meId = widget.auth.currentUser!.id;
    final others = users.where((u) => u.id != meId).toList();
    if (!mounted) return;

    final selected = await showModalBottomSheet<UserModel>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('Tin nhắn mới', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: others.length,
                itemBuilder: (context, i) {
                  final u = others[i];
                  final avatar = ApiConfig.resolveMediaUrl(u.avatarUrl);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                      child: avatar.isEmpty ? const Icon(Icons.person) : null,
                    ),
                    title: Text(u.username, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(u.fullName),
                    onTap: () => Navigator.of(context).pop(u),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selected != null && mounted) {
      await _openChat(selected);
    }
  }

  Future<void> _openChat(UserModel peer) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          api: widget.api,
          auth: widget.auth,
          ws: widget.ws,
          peer: peer,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tin nhắn', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Bắt đầu cuộc trò chuyện mới',
            icon: const Icon(Icons.edit_square),
            onPressed: _openNewChatSheet,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _conversations.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.forum_outlined, size: 52, color: Colors.grey),
                      const SizedBox(height: 10),
                      const Text('Chưa có cuộc trò chuyện nào'),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _openNewChatSheet,
                        child: const Text('Nhắn tin mới'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    itemCount: _conversations.length,
                    itemBuilder: (context, i) {
                      final conv = _conversations[i];
                      final avatar = ApiConfig.resolveMediaUrl(conv.peer.avatarUrl);
                      final isMeLast = conv.lastSenderId == widget.auth.currentUser!.id;
                      return ListTile(
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                          child: avatar.isEmpty ? const Icon(Icons.person) : null,
                        ),
                        title: Text(
                          conv.peer.username,
                          style: TextStyle(
                            fontWeight: conv.unreadCount > 0 ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${isMeLast ? 'Bạn: ' : ''}${conv.lastMessage}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: conv.unreadCount > 0 ? Colors.black : AppTheme.subtleText,
                            fontWeight: conv.unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                        trailing: conv.unreadCount > 0
                            ? CircleAvatar(
                                radius: 11,
                                backgroundColor: AppTheme.primary,
                                child: Text(
                                  '${conv.unreadCount}',
                                  style: const TextStyle(color: Colors.white, fontSize: 11),
                                ),
                              )
                            : null,
                        onTap: () => _openChat(conv.peer),
                      );
                    },
                  ),
                ),
    );
  }
}
