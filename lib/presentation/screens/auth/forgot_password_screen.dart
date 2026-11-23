import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../app.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _submitting = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _message = null;
      _error = null;
    });
    try {
      final client = context.read<ApiClient>();
      final res = await client.post('/auth/forgot-password', data: {
        'email': _emailController.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _message = res is Map && res['message'] != null
            ? '${res['message']}'
            : 'Link reset kata sandi telah dikirim ke email Anda.';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Kata Sandi')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            children: [
              Text(
                'Masukkan email Anda untuk mereset kata sandi',
                style: AppText.subtitle,
              ),
              const SizedBox(height: AppTheme.spaceLG),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppTheme.spaceMD),
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  ),
                  child: Text(_error!, style: const TextStyle(color: AppTheme.error)),
                ),
                const SizedBox(height: AppTheme.spaceMD),
              ],
              if (_message != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppTheme.spaceMD),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                  ),
                  child: Text(_message!, style: const TextStyle(color: Colors.green)),
                ),
                const SizedBox(height: AppTheme.spaceMD),
              ],
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'contoh@email.com',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) return 'Email wajib diisi.';
                  if (!email.contains('@')) return 'Email tidak valid.';
                  return null;
                },
              ),
              const SizedBox(height: AppTheme.spaceXL),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Kirim Link Reset'),
                ),
              ),
              const SizedBox(height: AppTheme.spaceLG),
              TextButton(
                onPressed: () => context.goNamed(Routes.login),
                child: const Text('Kembali ke Masuk'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
