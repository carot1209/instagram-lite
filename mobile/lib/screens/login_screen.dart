import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final AuthService auth;
  const LoginScreen({super.key, required this.auth});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.auth.login(_identifierCtrl.text.trim(), _passwordCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _fillDemo() {
    _identifierCtrl.text = 'minh.dev';
    _passwordCtrl.text = '123456';
  }

  Future<void> _openServerSettings() async {
    final urlCtrl = TextEditingController(text: ApiConfig.baseUrl);
    String? statusText;
    Color statusColor = AppTheme.subtleText;
    bool checking = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Địa chỉ Server Backend'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Nhập IP Wi-Fi máy tính (vd: http://192.168.1.10:3000) hoặc URL server đã deploy:',
                style: TextStyle(fontSize: 12.5, color: AppTheme.subtleText),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'http://192.168.1.10:3000',
                  isDense: true,
                ),
              ),
              if (statusText != null) ...[
                const SizedBox(height: 10),
                Text(statusText!, style: TextStyle(fontSize: 12.5, color: statusColor)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: checking
                  ? null
                  : () async {
                      final raw = urlCtrl.text.trim();
                      if (raw.isEmpty) return;
                      setDialogState(() {
                        checking = true;
                        statusText = 'Đang kiểm tra kết nối...';
                        statusColor = AppTheme.subtleText;
                      });
                      try {
                        final clean = raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
                        final res = await http
                            .get(Uri.parse('$clean/api/health'))
                            .timeout(const Duration(seconds: 5));
                        setDialogState(() {
                          checking = false;
                          if (res.statusCode == 200) {
                            statusText = 'Kết nối thành công!';
                            statusColor = Colors.green;
                          } else {
                            statusText = 'Server trả về mã ${res.statusCode}';
                            statusColor = AppTheme.danger;
                          }
                        });
                      } catch (e) {
                        setDialogState(() {
                          checking = false;
                          statusText = 'Không thể kết nối: $e';
                          statusColor = AppTheme.danger;
                        });
                      }
                    },
              child: const Text('Kiểm tra'),
            ),
            FilledButton(
              onPressed: () async {
                await ApiConfig.setBaseUrl(urlCtrl.text);
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) setState(() {});
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: _openServerSettings,
            icon: const Icon(Icons.dns_outlined, size: 18),
            label: const Text('Server'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Instagram Lite',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  ApiConfig.baseUrl,
                  style: const TextStyle(fontSize: 12, color: AppTheme.subtleText),
                ),
                const SizedBox(height: 30),
                TextField(
                  controller: _identifierCtrl,
                  decoration: const InputDecoration(hintText: 'Tên người dùng hoặc email'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(hintText: 'Mật khẩu'),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: AppTheme.danger, fontSize: 13)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: _loading ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Đăng nhập', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _fillDemo,
                  child: const Text('Điền nhanh tài khoản demo (minh.dev / 123456)'),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Chưa có tài khoản? ', style: TextStyle(color: AppTheme.subtleText)),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => RegisterScreen(auth: widget.auth)),
                        );
                      },
                      child: const Text(
                        'Đăng ký',
                        style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
