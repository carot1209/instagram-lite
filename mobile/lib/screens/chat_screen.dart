import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';
import '../models/message.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/ws_service.dart';
import '../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  final ApiService api;
  final AuthService auth;
  final WsService ws;
  final UserModel peer;

  const ChatScreen({
    super.key,
    required this.api,
    required this.auth,
    required this.ws,
    required this.peer,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  List<MessageModel> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _peerTyping = false;
  Timer? _typingDebounce;

  StreamSubscription<MessageModel>? _msgSub;
  StreamSubscription<({int fromUserId, bool isTyping})>? _typingSub;
  StreamSubscription<int>? _readSub;

  @override
  void initState() {
    super.initState();
    _load();

    _msgSub = widget.ws.onMessage.listen((msg) {
      final meId = widget.auth.currentUser!.id;
      final relevant = (msg.senderId == widget.peer.id && msg.receiverId == meId) ||
          (msg.senderId == meId && msg.receiverId == widget.peer.id);
      if (!relevant || _messages.any((m) => m.id == msg.id)) return;
      if (mounted) {
        setState(() {
          _messages.add(msg);
          if (msg.senderId == widget.peer.id) _peerTyping = false;
        });
        _scrollToBottom();
      }
    });

    _typingSub = widget.ws.onTyping.listen((evt) {
      if (evt.fromUserId != widget.peer.id) return;
      if (mounted) setState(() => _peerTyping = evt.isTyping);
    });

    _readSub = widget.ws.onMessagesRead.listen((byUserId) {
      if (byUserId != widget.peer.id || !mounted) return;
      setState(() {
        _messages = _messages.map((m) => m.isRead ? m : m.copyWith(isRead: true)).toList();
      });
    });
  }

  @override
  void dispose() {
    _typingDebounce?.cancel();
    widget.ws.sendTyping(widget.peer.id, false);
    _msgSub?.cancel();
    _typingSub?.cancel();
    _readSub?.cancel();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await widget.api.getMessages(widget.peer.id);
      if (mounted) {
        setState(() {
          _messages = list;
          _loading = false;
        });
        _scrollToBottom();
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onInputChanged(String val) {
    widget.ws.sendTyping(widget.peer.id, val.trim().isNotEmpty);
    _typingDebounce?.cancel();
    _typingDebounce = Timer(const Duration(seconds: 2), () {
      widget.ws.sendTyping(widget.peer.id, false);
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send({XFile? image}) async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty && image == null) return;
    if (_sending) return;

    setState(() => _sending = true);
    widget.ws.sendTyping(widget.peer.id, false);
    try {
      final msg = await widget.api.sendMessage(widget.peer.id, text, image: image);
      _inputCtrl.clear();
      if (mounted) {
        setState(() {
          if (!_messages.any((m) => m.id == msg.id)) {
            _messages.add(msg);
          }
          _sending = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _pickAndSendPhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 78, maxWidth: 1080);
    if (file != null) {
      await _send(image: file);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meId = widget.auth.currentUser!.id;
    final avatar = ApiConfig.resolveMediaUrl(widget.peer.avatarUrl);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
              child: avatar.isEmpty ? const Icon(Icons.person, size: 18) : null,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.peer.username, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(
                  _peerTyping ? 'Đang nhập...' : widget.peer.fullName,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _peerTyping ? AppTheme.primary : AppTheme.subtleText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      final isMe = m.senderId == meId;
                      final isLastMyMsg = isMe && i == _messages.length - 1;
                      final imgUrl = ApiConfig.resolveMediaUrl(m.imageUrl);

                      return Column(
                        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: imgUrl.isNotEmpty && m.content.isEmpty
                                ? const EdgeInsets.all(4)
                                : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
                            decoration: BoxDecoration(
                              color: isMe ? AppTheme.primary : const Color(0xFFEFEFEF),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (imgUrl.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Image.network(
                                      imgUrl,
                                      width: 210,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                                    ),
                                  ),
                                if (m.content.isNotEmpty) ...[
                                  if (imgUrl.isNotEmpty) const SizedBox(height: 6),
                                  Text(
                                    m.content,
                                    style: TextStyle(
                                      color: isMe ? Colors.white : Colors.black,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (isLastMyMsg && m.isRead)
                            const Padding(
                              padding: EdgeInsets.only(right: 6, bottom: 2),
                              child: Text('Đã xem', style: TextStyle(fontSize: 11, color: AppTheme.subtleText)),
                            ),
                        ],
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 8, 8, 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppTheme.border)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Gửi ảnh',
                    onPressed: _sending ? null : _pickAndSendPhoto,
                    icon: const Icon(Icons.photo_outlined, color: AppTheme.primary),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      onChanged: _onInputChanged,
                      decoration: const InputDecoration(
                        hintText: 'Nhắn tin...',
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: _sending ? null : () => _send(),
                    icon: const Icon(Icons.send_rounded, color: AppTheme.primary),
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
