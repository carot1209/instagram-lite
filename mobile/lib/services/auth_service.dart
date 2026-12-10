import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';
import '../models/user.dart';
import 'api_service.dart';
import 'ws_service.dart';

class AuthService extends ChangeNotifier {
  static const _tokenKey = 'ig_lite_jwt_token';
  static const _storage = FlutterSecureStorage();

  final ApiService api;
  final WsService ws;

  UserModel? _currentUser;
  String? _token;
  bool _initialized = false;

  AuthService({required this.api, required this.ws});

  UserModel? get currentUser => _currentUser;
  String? get token => _token;
  bool get isLoggedIn => _currentUser != null && _token != null;
  bool get isInitialized => _initialized;

  Future<void> init() async {
    await ApiConfig.init();
    final savedToken = await _storage.read(key: _tokenKey);
    if (savedToken != null && savedToken.isNotEmpty) {
      api.setToken(savedToken);
      try {
        _currentUser = await api.getMe();
        _token = savedToken;
        ws.connect(savedToken);
      } catch (_) {
        await _storage.delete(key: _tokenKey);
        api.setToken(null);
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> login(String identifier, String password) async {
    final res = await api.login(identifier, password);
    await _persistSession(res.token, res.user);
  }

  Future<void> register({
    required String username,
    required String email,
    required String password,
    String fullName = '',
  }) async {
    final res = await api.register(
      username: username,
      email: email,
      password: password,
      fullName: fullName,
    );
    await _persistSession(res.token, res.user);
  }

  Future<void> _persistSession(String token, UserModel user) async {
    await _storage.write(key: _tokenKey, value: token);
    _token = token;
    _currentUser = user;
    api.setToken(token);
    ws.connect(token);
    notifyListeners();
  }

  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    ws.disconnect();
    api.setToken(null);
    _token = null;
    _currentUser = null;
    notifyListeners();
  }
}
