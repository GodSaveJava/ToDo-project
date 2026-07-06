import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    if (phone.length != 11) {
      _toast('请输入 11 位手机号');
      return;
    }
    if (!_agreed) {
      _toast('请先勾选同意服务协议与隐私政策');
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
    if (phone.length != 11) {
      _toast('请输入 11 位手机号');
      return;
    }
    if (code.length < 4) {
      _toast('请输入正确验证码');
      return;
    }
    if (!_agreed) {
      _toast('请先勾选同意服务协议与隐私政策');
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
      body: Container(
        decoration: const BoxDecoration(gradient: AppTokens.backgroundGradient),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                children: [
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTokens.bgCard,
                      borderRadius: BorderRadius.circular(AppTokens.rCard),
                      border: AppTokens.appBorder(),
                      boxShadow: const [AppTokens.cardShadow],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '欢迎回来 👋',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '用手机号快速登录，继续你的轻量节奏。',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: AppTokens.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: '手机号',
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: AppTokens.bg2,
                            borderRadius: BorderRadius.circular(12),
                            border: AppTokens.appBorder(),
                          ),
                          child: const Text('+86'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(11),
                            ],
                            decoration: const InputDecoration(
                              hintText: '仅支持中国大陆 11 位手机号',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SectionCard(
                    title: '验证码',
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codeController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            decoration: const InputDecoration(
                              hintText: '4~6 位数字验证码',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 48,
                          child: FilledButton.tonal(
                            onPressed:
                                disabledSend ? null : () => _sendCode(auth),
                            child: Text(
                              _cooldown > 0
                                  ? '${_cooldown}s'
                                  : (auth.isSendingCode ? '发送中' : '获取验证码'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _agreed,
                          onChanged: (value) =>
                              setState(() => _agreed = value ?? false),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            '我已阅读并同意《服务协议》与《隐私政策》',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppTokens.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (auth.errorMessage.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 4),
                      child: Text(
                        auth.errorMessage,
                        style: const TextStyle(
                          color: AppTokens.accentPink,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: auth.isVerifying ? null : () => _verify(auth),
                      child: Text(auth.isVerifying ? '登录中...' : '注册 / 登录'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _SecurityHints(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppTokens.bgCard,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: AppTokens.appBorder(),
        boxShadow: const [AppTokens.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: AppTokens.inkMuted),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _SecurityHints extends StatelessWidget {
  const _SecurityHints();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTokens.bgCard,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: AppTokens.appBorder(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('安全说明', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          const _Hint('验证码仅用于登录，请勿告知他人。'),
          const _Hint('若收到异常短信，请及时修改密码并联系客服。'),
          const _Hint('系统会记录必要风控信息，仅用于防止盗用。'),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.check_circle_outline,
              size: 14,
              color: AppTokens.inkMuted,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppTokens.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}
