import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../theme.dart';
import '../ui_helpers.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController            = TextEditingController();
  final _emailController           = TextEditingController();
  final _passwordController        = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool   _isLoading      = false;
  bool   _obscurePass    = true;
  bool   _obscureConfirm = true;
  String _errorMessage   = "";

  @override
  void dispose() {
    _nameController.dispose(); _emailController.dispose();
    _passwordController.dispose(); _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final name    = _nameController.text.trim();
    final email   = _emailController.text.trim();
    final pass    = _passwordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    if (name.isEmpty || email.isEmpty || pass.isEmpty || confirm.isEmpty) {
      setState(() => _errorMessage = "Please fill in all fields."); return;
    }
    if (pass != confirm) {
      setState(() => _errorMessage = "Passwords do not match."); return;
    }
    if (pass.length < 6) {
      setState(() => _errorMessage = "Password must be at least 6 characters."); return;
    }

    setState(() { _isLoading = true; _errorMessage = ""; });
    try {
      final cred = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: pass);
      await FirebaseDatabase.instance.ref("users/${cred.user!.uid}").set({
        "name": name, "email": email,
      });
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context,
        FadeSlideRoute(page: const HomeScreen()), (r) => false);
    } on FirebaseAuthException catch (e) {
      String msg;
      switch (e.code) {
        case 'weak-password':        msg = "Password too weak."; break;
        case 'email-already-in-use': msg = "Account already exists."; break;
        case 'invalid-email':        msg = "Invalid email address."; break;
        default:                     msg = e.message ?? "Registration failed.";
      }
      setState(() => _errorMessage = msg);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(children: [
        Positioned(top: -60, left: -60,
          child: Container(width: 220, height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accent.withValues(alpha: 0.06)))),
        SafeArea(child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(children: [
              const SizedBox(height: 16),

              Row(children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border)),
                    child: const Icon(Icons.arrow_back_rounded,
                      color: AppColors.textPrimary, size: 20)),
                ),
                const SizedBox(width: 16),
                const Text("Create account",
                  style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
              ]),

              const SizedBox(height: 36),

              Container(
                width: 72, height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.accent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 24, spreadRadius: 2)],
                ),
                child: const Icon(Icons.person_add_rounded,
                  size: 32, color: Colors.white),
              ),
              const SizedBox(height: 12),
              const Text("Join Lockbox",
                style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              Text("Set up your secure access account",
                style: TextStyle(
                  fontSize: 13, color: AppColors.textSecondary)),

              const SizedBox(height: 32),

              _buildField(_nameController, "Full name",
                Icons.person_outline_rounded,
                capitalize: true),
              const SizedBox(height: 14),
              _buildField(_emailController, "Email address",
                Icons.email_outlined,
                keyboard: TextInputType.emailAddress),
              const SizedBox(height: 14),
              _buildField(_passwordController, "Password",
                Icons.lock_outline_rounded,
                obscure: _obscurePass,
                suffix: GestureDetector(
                  onTap: () => setState(() => _obscurePass = !_obscurePass),
                  child: Icon(
                    _obscurePass
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                    color: AppColors.textSecondary, size: 20))),
              const SizedBox(height: 14),
              _buildField(_confirmPasswordController, "Confirm password",
                Icons.lock_outline_rounded,
                obscure: _obscureConfirm,
                suffix: GestureDetector(
                  onTap: () => setState(
                    () => _obscureConfirm = !_obscureConfirm),
                  child: Icon(
                    _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                    color: AppColors.textSecondary, size: 20))),

              if (_errorMessage.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.error_outline_rounded,
                      color: AppColors.error, size: 16),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_errorMessage,
                      style: const TextStyle(
                        color: AppColors.error, fontSize: 12))),
                  ]),
                ),
              ],

              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity, height: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: _isLoading ? null : const LinearGradient(
                      colors: [AppColors.primary, Color(0xFF1E88E5)],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    ),
                    color: _isLoading ? AppColors.border : null,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: _isLoading ? [] : [BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isLoading
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5))
                      : const Text("Create Account",
                          style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700,
                            letterSpacing: 0.5)),
                  ),
                ),
              ),

              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text("Already have an account?  ",
                  style: TextStyle(
                    color: AppColors.textSecondary, fontSize: 14)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Text("Sign in",
                    style: TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 14)),
                ),
              ]),
              const SizedBox(height: 32),
            ]),
          ),
        )),
      ]),
    );
  }

  Widget _buildField(TextEditingController c, String label, IconData icon, {
    bool obscure = false, TextInputType? keyboard,
    bool capitalize = false, Widget? suffix,
  }) {
    return TextField(
      controller: c, obscureText: obscure, keyboardType: keyboard,
      textCapitalization: capitalize
        ? TextCapitalization.words : TextCapitalization.none,
      style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Icon(icon, color: AppColors.textSecondary, size: 20)),
        suffixIcon: suffix != null
          ? Padding(padding: const EdgeInsets.only(right: 4), child: suffix)
          : null,
        filled: true,
        fillColor: AppColors.darkBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
    );
  }
}