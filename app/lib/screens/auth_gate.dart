import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../services/repo.dart';
import 'family_setup_screen.dart';
import 'home_screen.dart';

class AuthGate extends StatelessWidget {
  final User? user;
  const AuthGate({super.key, this.user});

  @override
  Widget build(BuildContext context) {
    if (user == null) return const SignInScreen();
    final repo = context.read<Repo>();
    return FutureBuilder(
      future: repo.ensureUser(),
      builder: (_, f) => StreamBuilder(
        stream: repo.userDoc(),
        builder: (_, s) {
          if (!s.hasData) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final ids = List<String>.from(s.data!.data()?['familyIds'] ?? []);
          return ids.isEmpty
              ? const FamilySetupScreen()
              : HomeScreen(familyIds: ids);
        },
      ),
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirmPass = TextEditingController();
  bool _isRegister = false;
  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _confirmPass.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    final e = _email.text.trim();
    final p = _pass.text;
    if (e.isEmpty || !e.contains('@')) {
      return _snack('Please enter a valid email address.');
    }
    if (p.length < 6) {
      return _snack('Password must be at least 6 characters.');
    }
    if (_isRegister && p != _confirmPass.text) {
      return _snack('Passwords do not match.');
    }
    setState(() => _busy = true);
    try {
      if (_isRegister) {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: e, password: p);
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: e, password: p);
      }
    } on FirebaseAuthException catch (err) {
      _snack(err.message ?? 'Could not sign in. Please try again.');
    } catch (_) {
      _snack('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    var e = _email.text.trim();
    if (e.isEmpty || !e.contains('@')) {
      final ctrl = TextEditingController(text: e);
      final entered = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reset Password'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.emailAddress,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Send Reset Link'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (entered == null || entered.isEmpty) return;
      e = entered;
      _email.text = e;
    }
    if (!e.contains('@')) {
      return _snack('Please enter a valid email address.');
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: e);
      _snack(
          'Password reset link sent to $e (check Spam/Junk if not in Inbox).');
    } on FirebaseAuthException catch (err) {
      _snack(err.message ?? 'Could not send reset email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dark = AppColors.isDark(context);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: dark
              ? const RadialGradient(
                  center: Alignment(0, -0.6),
                  radius: 1.2,
                  colors: [Color(0xFF3A1E3F), AppColors.bg],
                )
              : null,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.sacredGradient),
                    child: const Center(
                        child: Text('ॐ',
                            style: TextStyle(fontSize: 52, color: Colors.white))),
                  ),
                  const SizedBox(height: 24),
                  Text('Vedic Family Hub',
                      style: t.headlineMedium!
                          .copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    'Celebrate every star birthday.\nStay connected to tradition, together.',
                    textAlign: TextAlign.center,
                    style: t.bodyMedium!
                        .copyWith(color: AppColors.mutedText(context)),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: _obscure,
                    textInputAction: _isRegister
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onSubmitted:
                        _isRegister ? null : (_) => _busy ? null : _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password (6+ characters)',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  if (_isRegister) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirmPass,
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _busy ? null : _submit(),
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy
                          ? 'Please wait…'
                          : (_isRegister ? 'Create Account' : 'Sign In')),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () {
                                _confirmPass.clear();
                                setState(() => _isRegister = !_isRegister);
                              },
                        child: Text(_isRegister
                            ? 'Already have an account? Sign In'
                            : 'New user? Create Account'),
                      ),
                      if (!_isRegister)
                        TextButton(
                          onPressed: _busy ? null : _forgotPassword,
                          child: const Text('Forgot?'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
