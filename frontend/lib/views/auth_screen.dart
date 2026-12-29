import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import 'main_shell.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _enterAfterAuth({required bool isNewUser}) async {
    final appState = context.read<AppStateNotifier>();
    appState.setPreferredModel(ApiService.currentPreferredModel);
    if (ApiService.currentDarkMode != null) {
      appState.setDarkMode(ApiService.currentDarkMode!);
    } else {
      appState.syncWithPhoneTheme();
    }
    appState.setPaymentReminders(ApiService.currentPaymentReminders);
    appState.setReminderDay(ApiService.currentReminderDay);
    appState.setCheckinReminders(ApiService.currentCheckinReminders);
    appState.setCheckinDay(ApiService.currentCheckinDay);

    if (ApiService.currentPaymentReminders) {
      NotificationService.scheduleMonthlyPaymentReminder(
        dayOfMonth: ApiService.currentReminderDay,
      );
    }
    if (ApiService.currentCheckinReminders) {
      NotificationService.scheduleMonthlyCheckinReminder(
        dayOfMonth: ApiService.currentCheckinDay,
      );
    }

    if (isNewUser) {
      appState.startCoachTour();
    } else {
      appState.dismissCoachTour();
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MainShell(initialIndex: isNewUser ? 1 : 0),
      ),
    );
  }

  Future<void> _loginDemo() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    await ApiService.loginDemoUser();
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    await _enterAfterAuth(isNewUser: false);
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = true);

      final success = await ApiService.authenticateUser(
        email: _emailController.text,
        password: _passwordController.text,
        name: _nameController.text,
        isLogin: _isLogin,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (success) {
        await _enterAfterAuth(isNewUser: !_isLogin);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          'assets/images/KiraKiraLogo.png',
                          width: 104,
                          height: 104,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      _isLogin ? 'Welcome Back' : 'Create KiraKira Account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isLogin
                          ? 'Sign in to optimize your debt & savings'
                          : 'Start your AI-guided journey to debt freedom',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Username / Full Name (Register only — clean 3-field registration)
                    if (!_isLogin) ...[
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Username / Full Name',
                          hintText: 'e.g. aryakarim',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (val) => (val == null || val.trim().length < 2)
                            ? 'Please enter a username or name'
                            : null,
                      ),
                      const SizedBox(height: 14),
                    ],

                    TextFormField(
                      controller: _emailController,
                      keyboardType: _isLogin
                          ? TextInputType.text
                          : TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: _isLogin
                            ? 'Email or Username'
                            : 'Email Address',
                        hintText: _isLogin
                            ? 'name@student.upm.edu.my or username'
                            : 'name@student.upm.edu.my',
                        prefixIcon: Icon(
                          _isLogin ? Icons.person_outline : Icons.email_outlined,
                        ),
                      ),
                      validator: (val) {
                        final v = val?.trim() ?? '';
                        if (_isLogin) {
                          return v.length < 2
                              ? 'Enter your email or username'
                              : null;
                        }
                        return !v.contains('@')
                            ? 'Please enter a valid email'
                            : null;
                      },
                    ),
                    const SizedBox(height: 14),

                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () {
                            setState(() => _obscurePassword = !_obscurePassword);
                          },
                        ),
                      ),
                      validator: (val) => (val == null || val.length < 6)
                          ? 'Password must be at least 6 characters'
                          : null,
                    ),
                    const SizedBox(height: 24),

                    ElevatedButton(
                      onPressed: _isSubmitting ? null : _submitForm,
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isLogin ? 'Sign In' : 'Create Account'),
                    ),
                    const SizedBox(height: 18),

                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _isLogin
                              ? "Don't have an account?"
                              : 'Already have an account?',
                          style: TextStyle(
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _isLogin = !_isLogin),
                          child: Text(
                            _isLogin ? 'Register Now' : 'Sign In',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
            Positioned(
              top: 10,
              right: 14,
              child: IconButton.filledTonal(
                tooltip: 'Try Demo Account',
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                  foregroundColor: AppColors.primary,
                ),
                onPressed: _isSubmitting ? null : _loginDemo,
                icon: const Icon(Icons.play_arrow_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
