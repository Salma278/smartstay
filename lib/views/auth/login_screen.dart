import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';
import '../../core/constants/app_color.dart';
import '../../core/theme/app_decoration.dart';
import '../../model/auth/domain/usecases/clear_session_use_case.dart';
import '../../model/auth/domain/usecases/sign_in_use_case.dart';

class LoginScreen extends StatefulWidget {
  LoginScreen({
    super.key,
    SignInUseCase? signInUseCase,
    ClearSessionUseCase? clearSessionUseCase,
  }) : _signInUseCase =
           signInUseCase ?? InjectionContainer.I.auth.signInUseCase,
       _clearSessionUseCase =
           clearSessionUseCase ?? InjectionContainer.I.auth.clearSessionUseCase;

  final SignInUseCase _signInUseCase;
  final ClearSessionUseCase _clearSessionUseCase;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  bool _hidePass = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  bool _isValidEmail(String v) {
    return RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(v.trim());
  }

  bool _isStrongPassword(String v) => v.trim().length >= 8;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final email = _emailCtrl.text.trim();
      final password = _passCtrl.text.trim();
      final session = await widget._signInUseCase(
        email: email,
        password: password,
      );

      if (!mounted || session == null) return;

      if (session.isAdmin) {
        await widget._clearSessionUseCase();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Acces admin indisponible sur mobile. Utilise la version web admin.',
            ),
          ),
        );
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Connexion reussie')));
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const NavigatorScreen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const AppTextStyles.style(
        color: AppColors.hint,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        fontFamily: 'Inter',
      ),
      prefixIcon: Icon(icon, color: AppColors.hint),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.white.withValues(alpha: 0.92),
      border: OutlineInputBorder(borderRadius: AppRadius.circular(17)),
      enabledBorder: AppDecoration.authBorder(AppColors.softBorder),
      focusedBorder: AppDecoration.authBorder(AppColors.seed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      body: SizedBox.expand(
        child: ColoredBox(
          color: AppColors.background,
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: AppSpacingInsets.fromLTRB(0, 0, 0, bottomInset + 18),
                child: Padding(
                  padding: const AppSpacingInsets.symmetric(horizontal: 22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 28),
                        Center(
                          child: Image.asset(
                            'assets/logo.jpeg',
                            height: 120,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Bienvenue',
                          style: AppTextStyles.style(
                            color: AppColors.titleDark,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            fontFamily: 'Inter',
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Connecte-toi avec ton compte proprietaire ou etudiant.',
                          style: AppTextStyles.style(
                            color: AppColors.muted,
                            fontSize: 15.5,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                        ),
                        const SizedBox(height: 18),
                        _GlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Adresse email',
                                style: AppTextStyles.style(
                                  color: AppColors.titleDark,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                validator: (value) {
                                  final v = (value ?? '').trim();
                                  if (v.isEmpty) {
                                    return 'Email obligatoire';
                                  }
                                  if (!_isValidEmail(v)) {
                                    return 'Email invalide';
                                  }
                                  return null;
                                },
                                decoration: _decoration(
                                  hint: 'Numero mobile ou e-mail',
                                  icon: Icons.email_rounded,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Mot de passe',
                                style: AppTextStyles.style(
                                  color: AppColors.titleDark,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Inter',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _passCtrl,
                                obscureText: _hidePass,
                                validator: (value) {
                                  final v = (value ?? '').trim();
                                  if (v.isEmpty) {
                                    return 'Mot de passe obligatoire';
                                  }
                                  if (!_isStrongPassword(v)) {
                                    return 'Minimum 8 caracteres';
                                  }
                                  return null;
                                },
                                decoration: _decoration(
                                  hint: 'Mot de passe',
                                  icon: Icons.lock_rounded,
                                  suffix: IconButton(
                                    onPressed: () {
                                      setState(() => _hidePass = !_hidePass);
                                    },
                                    icon: Icon(
                                      _hidePass
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                      color: AppColors.hint,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () {
                                    Navigator.pushNamed(context, '/forgot');
                                  },
                                  child: const Text(
                                    'Mot de passe oublie ?',
                                    style: AppTextStyles.style(
                                      color: AppColors.seed,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _PrimaryButton(
                                text: _isSubmitting
                                    ? 'Connexion...'
                                    : 'Se connecter',
                                icon: Icons.login_rounded,
                                onPressed: _isSubmitting ? null : _submit,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Pas encore de compte ? ',
                              style: AppTextStyles.style(
                                color: AppColors.muted,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Inter',
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pushNamed(context, '/register');
                              },
                              child: const Text(
                                "S'inscrire",
                                style: AppTextStyles.style(
                                  color: AppColors.seed,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.92),
        borderRadius: AppRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 1.2),
        boxShadow: AppDecoration.cardShadow,
      ),
      child: child,
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.text,
    required this.icon,
    required this.onPressed,
  });

  final String text;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.circular(40),
          gradient: AppDecoration.authButtonGradient,
          boxShadow: AppDecoration.authButtonShadow,
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.transparent,
            shadowColor: AppColors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.circular(40),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                text,
                style: const AppTextStyles.style(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.white,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(width: 10),
              Icon(icon, color: AppColors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}


