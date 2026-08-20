import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../widgets/auth_layout.dart';
import '../../../services/auth_controller.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();

  final _emailController = TextEditingController();

  final _phoneController = TextEditingController();

  final _passwordController = TextEditingController();

  final _confirmController = TextEditingController();

  bool _obscurePassword = true;

  bool _submitting = false;

  String? _generalError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _generalError = null;
    });

    final auth = context.read<AuthController>();
    try {
      await auth.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
        passwordConfirmation: _confirmController.text,
      );
      if (mounted) context.goNamed(Routes.home);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _generalError = _friendlyMessage(e));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_friendlyMessage(e)),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _friendlyMessage(ApiException e) {
    if (e.isValidation) {
      // Check for the most common validation fields
      for (final field in ['email', 'name', 'phone', 'password']) {
        final errs = e.fieldErrors[field];
        if (errs != null && errs.isNotEmpty) return errs.first;
      }
    }
    return e.message;
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Daftar Akun Baru',
      subtitle: 'Bergabung dengan Primajasa',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── General error banner ─────────────────────────
            if (_generalError != null) ...[
              _ErrorBanner(message: _generalError!),
              const SizedBox(height: AppTheme.spaceLG),
            ],

            // ── Name field ──────────────────────────────────
            TextFormField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Lengkap',
                hintText: 'Masukkan nama lengkap',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: (value) {
                final name = value?.trim() ?? '';
                if (name.isEmpty) return 'Nama wajib diisi.';
                if (name.length < 3) return 'Nama minimal 3 karakter.';
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceLG),

            // ── Email field ─────────────────────────────────
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(
                labelText: 'Email',
                hintText: 'contoh@email.com',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) return 'Email wajib diisi.';
                if (!email.contains('@') || !email.contains('.')) {
                  return 'Format email tidak valid.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceLG),

            // ── Phone field ─────────────────────────────────
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'No. HP',
                hintText: '08xxxxxxxxxx',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (value) {
                final phone = value?.trim() ?? '';
                if (phone.isEmpty) return 'Nomor telepon wajib diisi.';
                if (phone.length < 10) {
                  return 'Nomor telepon minimal 10 digit.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceLG),

            // ── Password field ──────────────────────────────
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Password',
                hintText: 'Buat password baru',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 22,
                  ),
                  onPressed: () => setState(
                    () => _obscurePassword = !_obscurePassword,
                  ),
                ),
              ),
              validator: (value) {
                final password = value ?? '';
                if (password.isEmpty) return 'Password wajib diisi.';
                if (password.length < 8) {
                  return 'Minimal 8 karakter.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceLG),

            // ── Confirm password field ──────────────────────
            TextFormField(
              controller: _confirmController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Konfirmasi Password',
                hintText: 'Ulangi password',
                prefixIcon: Icon(Icons.lock_outline_rounded),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Konfirmasi password wajib diisi.';
                }
                if (value != _passwordController.text) {
                  return 'Konfirmasi password tidak sama.';
                }
                return null;
              },
            ),

            // ── Password hint ───────────────────────────────
            const SizedBox(height: AppTheme.spaceSM),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppTheme.textSecondary.withValues(alpha: 0.7),
                ),
                const SizedBox(width: AppTheme.spaceXS),
                Expanded(
                  child: Text(
                    'Minimal 8 karakter, 1 angka, dan 1 simbol.',
                    style: AppText.caption.copyWith(
                      color: AppTheme.textSecondary.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceXXL),

            // ── Register button ─────────────────────────────
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text('Daftar'),
              ),
            ),

            // ── Divider ──────────────────────────────────────
            const SizedBox(height: AppTheme.spaceXXXL),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceLG,
                  ),
                  child: Text('atau', style: AppText.caption),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: AppTheme.spaceXXXL),

            // ── Login link ──────────────────────────────────
            SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed:
                    _submitting
                        ? null
                        : () => context.goNamed(Routes.login),
                    child: const Text('Masuk ke Akun'),
              ),
            ),
            const SizedBox(height: AppTheme.spaceXXL),

            // ── Bottom text ──────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Sudah punya akun? ', style: AppText.bodySmall),
                GestureDetector(
                  onTap: _submitting
                      ? null
                      : () => context.goNamed(Routes.login),
                  child: Text(
                    'Masuk',
                    style: AppText.bodySmall.copyWith(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline error banner shown at the top of the form.
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceLG,
        vertical: AppTheme.spaceMD,
      ),
      decoration: BoxDecoration(
        color: AppTheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        border: Border.all(
          color: AppTheme.error.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.error,
            size: 20,
          ),
          const SizedBox(width: AppTheme.spaceSM),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.error,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
