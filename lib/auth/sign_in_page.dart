import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isRegister = false;
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('登入失敗：$e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 20),
                const Text(
                  '歡迎回來',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  _isRegister ? '建立新帳號' : '登入你的帳號',
                  style: const TextStyle(color: Color(0xFF6C6C6C)),
                ),
                const SizedBox(height: 24),
                if (_isRegister)
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: '暱稱',
                      hintText: '例如：小米',
                    ),
                  ),
                if (_isRegister) const SizedBox(height: 12),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '密碼',
                  ),
                ),
                if (_isRegister) const SizedBox(height: 12),
                if (_isRegister)
                  TextField(
                    controller: _confirmPasswordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '確認密碼',
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _loading
                      ? null
                      : () => _run(() async {
                            final email = _emailController.text.trim();
                            final password = _passwordController.text.trim();
                            final confirmPassword =
                                _confirmPasswordController.text.trim();
                            final name = _nameController.text.trim();
                            if (_isRegister) {
                              if (password != confirmPassword) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('兩次密碼不一致'),
                                  ),
                                );
                                return;
                              }
                              await auth.signUpWithEmail(
                                email: email,
                                password: password,
                                displayName: name.isEmpty ? null : name,
                              );
                            } else {
                              await auth.signInWithEmail(
                                email: email,
                                password: password,
                              );
                            }
                          }),
                  child: Text(_isRegister ? '註冊' : '登入'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loading
                      ? null
                      : () => _run(auth.signInWithGoogle),
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('使用 Google 登入'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _loading
                      ? null
                      : () => _run(auth.signInWithFacebook),
                  icon: const Icon(Icons.facebook_outlined),
                  label: const Text('使用 Facebook 登入'),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() => _isRegister = !_isRegister),
                  child: Text(
                    _isRegister ? '已有帳號？直接登入' : '還沒有帳號？建立新帳號',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
