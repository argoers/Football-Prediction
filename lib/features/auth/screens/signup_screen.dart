import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:football_prediction/core/constants/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/navigation/app_shell.dart';
import '../services/auth_service.dart';
import '../../../shared/utils/snackbar.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final supabase = Supabase.instance.client;
  late final AuthService _authService = AuthService(supabase);

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loadingEmail = false;
  bool _loadingGoogle = false;

  StreamSubscription<AuthState>? _authSub;

  bool get _isBusy => _loadingEmail || _loadingGoogle;

  @override
  void initState() {
    super.initState();

    _authSub = supabase.auth.onAuthStateChange.listen((data) {
      final session = data.session;
      if (session != null) _goHome();
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _goHome() {
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const AppShell()));
  }

  Future<void> _signUpWithEmail() async {
    setState(() => _loadingEmail = true);

    try {
      final fullName = _nameController.text.trim();
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      if (fullName.isEmpty) {
        showSnackBar(context, 'Please enter your full name');
        return;
      }
      if (email.isEmpty || password.isEmpty) {
        showSnackBar(context, 'Please enter email and password');
        return;
      }
      if (password.length < 6) {
        showSnackBar(context, 'Password must be at least 6 characters');
        return;
      }

      final res = await _authService.signUpWithEmail(
        email: email,
        password: password,
        fullName: fullName,
      );

      if (res.session == null) {
        showSnackBar(
          context,
          'Account created! Please check your email to confirm.',
        );
        return;
      }

      _goHome();
    } on AuthException catch (e) {
      showSnackBar(context, e.message);
    } catch (_) {
      showSnackBar(context, 'Unexpected error occurred');
    } finally {
      if (mounted) setState(() => _loadingEmail = false);
    }
  }

  Future<void> _signUpWithGoogle() async {
    setState(() => _loadingGoogle = true);

    try {
      await _authService.signInWithGoogle();
    } on AuthException catch (e) {
      showSnackBar(context, e.message);
    } catch (_) {
      showSnackBar(context, 'Google signup failed');
    } finally {
      if (mounted) setState(() => _loadingGoogle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(36, 0, 36, 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/logo.png',
                width: 70,
                height: 70,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 16),

              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Sign up",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.blueDark,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Full name",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !_isBusy,
                decoration: InputDecoration(
                  hintText: "Enter your full name",
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.blueDark,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Email",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !_isBusy,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: "Enter your email",
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.blueDark,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Password",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                enabled: !_isBusy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: "Enter your password",
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.blueDark,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isBusy ? null : _signUpWithEmail,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blueLight,
                    foregroundColor: Colors.white,
                  ),
                  child: _loadingEmail
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text("Sign up"),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: const [
                  Expanded(
                    child: Divider(
                      color: AppColors.divider,
                      thickness: 1,
                      endIndent: 12,
                    ),
                  ),
                  Text("Or continue with"),
                  Expanded(
                    child: Divider(
                      color: AppColors.divider,
                      thickness: 1,
                      indent: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _isBusy ? null : _signUpWithGoogle,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.blueLight,
                      side: const BorderSide(color: AppColors.blueLight),
                    ),
                    icon: _loadingGoogle
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.g_mobiledata, size: 28),
                    label: const Text("Google"),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              RichText(
                text: TextSpan(
                  children: [
                    const TextSpan(
                      text: "Already have an account? ",
                      style: TextStyle(color: Colors.black, fontSize: 14),
                    ),
                    TextSpan(
                      text: "Log in",
                      style: const TextStyle(
                        color: AppColors.blueLight,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = _isBusy
                            ? null
                            : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
