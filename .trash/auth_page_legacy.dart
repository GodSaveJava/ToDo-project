import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../auth_controller.dart';
import '../auth_providers.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();

  int _cooldown = 0;
  Timer? _timer;
  bool _agreed = false;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  Future<void> _sendCode(AuthController auth) async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      _toast('请输入手机号');
      return;
    }
    if (!_agreed) {
      _toast('请先同意服务协议与隐私政策');
      return;
    }
    final res = await auth.sendSmsCode(phone: phone);
    _toast(res.message);
    if (res.success) _startCooldown(res.retryAfterSeconds);
  }

  Future<void> _verify(AuthController auth) async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();
    if (phone.isEmpty) {
      _toast('请输入手机号');
      return;
    }
    if (code.length < 4) {
      _toast('请输入验证码');
      return;
    }
    if (!_agreed) {
      _toast('请先同意服务协议与隐私政策');
      return;
    }
    final res = await auth.verifyCode(phone: phone, code: code);
    _toast(res.message);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final disabledSend = _cooldown > 0 || auth.isSendingCode;

    return Scaffold(
      backgroundColor: AppTokens.bg0,
      body: SafeArea(
        child: Stack(
          children: [
            const _AuroraBackground(),
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    '欢迎回来',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '用 +86 手机号快速注册 / 登录，开启你的安心节奏。',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white70,
                          height: 1.4,
                        ),
                  ),
                  const SizedBox(height: 26),
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('手机号', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppTokens.bg2,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withOpacity(0.06)),
                              ),
                              child: const Text('+86', style: TextStyle(color: Colors.white)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  hintText: '请输入中国大陆手机号',
                                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
                                  filled: true,
                                  fillColor: AppTokens.bg2,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  contentPadding:
                                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('短信验证码', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _codeController,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  hintText: '输入 4-6 位验证码',
                                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
                                  filled: true,
                                  fillColor: AppTokens.bg2,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  contentPadding:
                                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 44,
                              child: TextButton(
                                onPressed: disabledSend ? null : () => _sendCode(auth),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: disabledSend
                                      ? Colors.white.withOpacity(0.08)
                                      : AppTokens.accentIndigo.withOpacity(0.25),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(color: Colors.white.withOpacity(0.08)),
                                  ),
                                ),
                                child: Text(
                                  _cooldown > 0
                                      ? '${_cooldown}s'
                                      : (auth.isSendingCode ? '发送中' : '获取验证码'),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Checkbox(
                        value: _agreed,
                        onChanged: (v) => setState(() => _agreed = v ?? false),
                        activeColor: AppTokens.accentBlue,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '我已阅读并同意《服务协议》与《隐私政策》',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Colors.white70,
                              ),
                        ),
                      ),
                    ],
                  ),
                  if (auth.errorMessage.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        auth.errorMessage,
                        style: const TextStyle(color: AppTokens.accentPink, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: auth.isVerifying ? null : () => _verify(auth),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTokens.accentBlue,
                        foregroundColor: AppTokens.bg0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text(
                        auth.isVerifying ? '正在登录…' : '注册 / 登录',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SecurityHints(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
