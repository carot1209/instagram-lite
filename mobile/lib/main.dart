import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/ws_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const InstagramLiteApp());
}

class InstagramLiteApp extends StatefulWidget {
  const InstagramLiteApp({super.key});

  @override
  State<InstagramLiteApp> createState() => _InstagramLiteAppState();
}

class _InstagramLiteAppState extends State<InstagramLiteApp> {
  late final ApiService _api;
  late final WsService _ws;
  late final AuthService _auth;

  @override
  void initState() {
    super.initState();
    _api = ApiService();
    _ws = WsService();
    _auth = AuthService(api: _api, ws: _ws)..init();
  }

  @override
  void dispose() {
    _ws.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Instagram Lite',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AnimatedBuilder(
        animation: _auth,
        builder: (context, _) {
          if (!_auth.isInitialized) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (!_auth.isLoggedIn) {
            return LoginScreen(auth: _auth);
          }
          return HomeShell(api: _api, auth: _auth, ws: _ws);
        },
      ),
    );
  }
}
