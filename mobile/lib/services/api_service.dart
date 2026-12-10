import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';
import '../models/message.dart';
import '../models/post.dart';
import '../models/reel.dart';
import '../models/story.dart';
import '../models/user.dart';

class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, this.statusCode);

  @override
  String toString() => message;
}

class ApiService {
  String? _token;

  void setToken(String? token) {
    _token = token;
  }

  Map<String, String> _headers({bool json = true}) {
    final map = <String, String>{};
    if (json) map['Content-Type'] = 'application/json';
    if (_token != null && _token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_token';
    }
    return map;
  }

  Map<String, dynamic> _decode(http.Response res) {
    final data = res.body.isNotEmpty
        ? jsonDecode(res.body) as Map<String, dynamic>
        : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        (data['error'] ?? 'Request failed (${res.statusCode})').toString(),
        res.statusCode,
      );
    }
    return data;
  }

  // ---- Auth ----
  Future<({String token, UserModel user})> login(String identifier, String password) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/auth/login'),
      headers: _headers(),
      body: jsonEncode({'identifier': identifier, 'password': password}),
    );
    final data = _decode(res);
    return (
      token: data['token'] as String,
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<({String token, UserModel user})> register({
    required String username,
    required String email,
    required String password,
    String fullName = '',
  }) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/auth/register'),
      headers: _headers(),
      body: jsonEncode({
        'username': username,
        'email': email,
        'password': password,
        'full_name': fullName,
      }),
    );
    final data = _decode(res);
    return (
      token: data['token'] as String,
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<UserModel> getMe() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/auth/me'),
      headers: _headers(),
    );
    final data = _decode(res);
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  // ---- Posts ----
  Future<List<PostModel>> getFeed({int limit = 20, int offset = 0}) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/posts?limit=$limit&offset=$offset'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['posts'] as List<dynamic>)
        .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PostModel>> getSavedPosts() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/posts/saved'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['posts'] as List<dynamic>)
        .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PostModel> createPost({required XFile image, required String caption}) async {
    final req = http.MultipartRequest('POST', Uri.parse('${ApiConfig.baseUrl}/api/posts'));
    req.headers.addAll(_headers(json: false));
    req.fields['caption'] = caption;
    final bytes = await image.readAsBytes();
    req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: image.name));

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    final data = _decode(res);
    return PostModel.fromJson(data['post'] as Map<String, dynamic>);
  }

  Future<({bool liked, int likesCount})> toggleLike(int postId) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/posts/$postId/like'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (
      liked: data['liked'] == true,
      likesCount: (data['likes_count'] as num).toInt(),
    );
  }

  Future<bool> toggleSave(int postId) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/posts/$postId/save'),
      headers: _headers(),
    );
    final data = _decode(res);
    return data['saved'] == true;
  }

  Future<List<CommentModel>> getComments(int postId) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/posts/$postId/comments'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['comments'] as List<dynamic>)
        .map((e) => CommentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CommentModel> addComment(int postId, String content) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/posts/$postId/comments'),
      headers: _headers(),
      body: jsonEncode({'content': content}),
    );
    final data = _decode(res);
    return CommentModel.fromJson(data['comment'] as Map<String, dynamic>);
  }

  // ---- Stories (24h) ----
  Future<List<StoryGroup>> getStories() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/stories'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['story_groups'] as List<dynamic>)
        .map((e) => StoryGroup.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> createStory({required XFile image, String caption = ''}) async {
    final req = http.MultipartRequest('POST', Uri.parse('${ApiConfig.baseUrl}/api/stories'));
    req.headers.addAll(_headers(json: false));
    req.fields['caption'] = caption;
    final bytes = await image.readAsBytes();
    req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: image.name));

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    _decode(res);
  }

  Future<void> viewStory(int storyId) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/stories/$storyId/view'),
      headers: _headers(),
    );
    _decode(res);
  }

  // ---- Direct Messages ----
  Future<List<ConversationModel>> getConversations() async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/messages/conversations'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['conversations'] as List<dynamic>)
        .map((e) => ConversationModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MessageModel>> getMessages(int peerId) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/messages/$peerId'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['messages'] as List<dynamic>)
        .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MessageModel> sendMessage(int peerId, String content, {XFile? image}) async {
    if (image != null) {
      final req = http.MultipartRequest('POST', Uri.parse('${ApiConfig.baseUrl}/api/messages/$peerId'));
      req.headers.addAll(_headers(json: false));
      req.fields['content'] = content;
      final bytes = await image.readAsBytes();
      req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: image.name));
      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      final data = _decode(res);
      return MessageModel.fromJson(data['message'] as Map<String, dynamic>);
    }

    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/messages/$peerId'),
      headers: _headers(),
      body: jsonEncode({'content': content}),
    );
    final data = _decode(res);
    return MessageModel.fromJson(data['message'] as Map<String, dynamic>);
  }

  // ---- Reels ----
  Future<List<ReelModel>> getReels({int limit = 15, int offset = 0}) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/reels?limit=$limit&offset=$offset'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['reels'] as List<dynamic>)
        .map((e) => ReelModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ReelModel> createReel({required XFile video, String caption = ''}) async {
    final req = http.MultipartRequest('POST', Uri.parse('${ApiConfig.baseUrl}/api/reels'));
    req.headers.addAll(_headers(json: false));
    req.fields['caption'] = caption;
    final bytes = await video.readAsBytes();
    req.files.add(http.MultipartFile.fromBytes('video', bytes, filename: video.name));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    final data = _decode(res);
    return ReelModel.fromJson(data['reel'] as Map<String, dynamic>);
  }

  Future<({bool liked, int likesCount})> toggleReelLike(int reelId) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/reels/$reelId/like'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (
      liked: data['liked'] == true,
      likesCount: (data['likes_count'] as num).toInt(),
    );
  }

  Future<List<CommentModel>> getReelComments(int reelId) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/reels/$reelId/comments'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (data['comments'] as List<dynamic>)
        .map((e) => CommentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CommentModel> addReelComment(int reelId, String content) async {
    final res = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/api/reels/$reelId/comments'),
      headers: _headers(),
      body: jsonEncode({'content': content}),
    );
    final data = _decode(res);
    return CommentModel.fromJson(data['comment'] as Map<String, dynamic>);
  }

  // ---- Users ----
  Future<List<UserModel>> listUsers({String query = ''}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/users')
        .replace(queryParameters: query.isEmpty ? null : {'q': query});
    final res = await http.get(uri, headers: _headers());
    final data = _decode(res);
    return (data['users'] as List<dynamic>)
        .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<({UserModel user, List<PostModel> posts})> getUserProfile(int userId) async {
    final res = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/api/users/$userId'),
      headers: _headers(),
    );
    final data = _decode(res);
    return (
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
      posts: (data['posts'] as List<dynamic>)
          .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
