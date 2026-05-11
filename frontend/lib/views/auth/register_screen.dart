import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/password_policy.dart';
import 'package:smartstay/model/auth/domain/usecases/register_use_case.dart';

import '../../core/constants/app_color.dart';
import '../../core/theme/app_decoration.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  final RegisterUseCase _registerUseCase =
      InjectionContainer.I.auth.registerUseCase;

  bool _hidePass = true;
  bool _hideConfirm = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  bool _isValidEmail(String v) {
    return RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(v.trim());
  }

  bool _isStrongPassword(String v) {
    return PasswordPolicy.isValid(v);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final created = await _registerUseCase(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text.trim(),
      );

      if (!mounted || !created) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Compte cree avec succes')));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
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
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.softBorder, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(17),
        borderSide: const BorderSide(color: AppColors.seed, width: 2),
      ),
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: AppSpacingInsets.fromLTRB(
                      0,
                      0,
                      0,
                      bottomInset + 16,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Padding(
                          padding: const AppSpacingInsets.symmetric(
                            horizontal: 22,
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () => Navigator.pop(context),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      color: AppColors.titleDark,
                                    ),
                                  ),
                                  const Expanded(
                                    child: Text(
                                      "Créer un compte étudiant",
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.style(
                                        color: AppColors.hexFF0F172A,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        fontFamily: 'Inter',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 48),
                                ],
                              ),
                              Expanded(
                                child: Center(
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Image.asset(
                                          "assets/logo.jpeg",
                                          height: 100,
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.high,
                                        ),
                                        const SizedBox(height: 10),
                                        const Text(
                                          "Cette inscription est reservee aux etudiants. Les comptes proprietaire sont ajoutes par un administrateur.",
                                          textAlign: TextAlign.center,
                                          style: AppTextStyles.style(
                                            fontSize: 14.5,
                                            height: 1.2,
                                            color: AppColors.muted,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        _GlassCard(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                "Nom complet",
                                                style: AppTextStyles.style(
                                                  color: AppColors.hexFF0F172A,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              TextFormField(
                                                controller: _nameCtrl,
                                                validator: (value) {
                                                  final v = (value ?? "")
                                                      .trim();
                                                  if (v.isEmpty) {
                                                    return "Nom obligatoire";
                                                  }
                                                  if (v.length < 3) {
                                                    return "Min 3 caractères";
                                                  }
                                                  return null;
                                                },
                                                decoration: _decoration(
                                                  hint: "Nom complet",
                                                  icon: Icons.person_rounded,
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              const Text(
                                                "Adresse email",
                                                style: AppTextStyles.style(
                                                  color: AppColors.hexFF0F172A,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              TextFormField(
                                                controller: _emailCtrl,
                                                keyboardType:
                                                    TextInputType.emailAddress,
                                                validator: (value) {
                                                  final v = (value ?? "")
                                                      .trim();
                                                  if (v.isEmpty) {
                                                    return "Email obligatoire";
                                                  }
                                                  if (!_isValidEmail(v)) {
                                                    return "Email invalide";
                                                  }
                                                  return null;
                                                },
                                                decoration: _decoration(
                                                  hint:
                                                      "Numéro mobile ou e-mail",
                                                  icon: Icons.email_rounded,
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              const Text(
                                                "Mot de passe",
                                                style: AppTextStyles.style(
                                                  color: AppColors.hexFF0F172A,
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
                                                  final v = (value ?? "")
                                                      .trim();
                                                  if (v.isEmpty) {
                                                    return "Mot de passe obligatoire";
                                                  }
                                                  if (!_isStrongPassword(v)) {
                                                    return PasswordPolicy
                                                        .errorMessage;
                                                  }
                                                  return null;
                                                },
                                                decoration: _decoration(
                                                  hint: "••••••••",
                                                  icon: Icons.lock_rounded,
                                                  suffix: IconButton(
                                                    onPressed: () {
                                                      setState(
                                                        () => _hidePass =
                                                            !_hidePass,
                                                      );
                                                    },
                                                    icon: Icon(
                                                      _hidePass
                                                          ? Icons
                                                                .visibility_off_rounded
                                                          : Icons
                                                                .visibility_rounded,
                                                      color: const Color(
                                                        0xFF9CA3AF,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              const Text(
                                                "Confirmer mot de passe",
                                                style: AppTextStyles.style(
                                                  color: AppColors.hexFF0F172A,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              TextFormField(
                                                controller: _confirmCtrl,
                                                obscureText: _hideConfirm,
                                                validator: (value) {
                                                  final v = (value ?? "")
                                                      .trim();
                                                  if (v.isEmpty) {
                                                    return "Confirmation obligatoire";
                                                  }
                                                  if (v !=
                                                      _passCtrl.text.trim()) {
                                                    return "Les mots de passe ne correspondent pas";
                                                  }
                                                  return null;
                                                },
                                                decoration: _decoration(
                                                  hint: "••••••••",
                                                  icon: Icons
                                                      .lock_outline_rounded,
                                                  suffix: IconButton(
                                                    onPressed: () {
                                                      setState(
                                                        () => _hideConfirm =
                                                            !_hideConfirm,
                                                      );
                                                    },
                                                    icon: Icon(
                                                      _hideConfirm
                                                          ? Icons
                                                                .visibility_off_rounded
                                                          : Icons
                                                                .visibility_rounded,
                                                      color: const Color(
                                                        0xFF9CA3AF,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 16),
                                              _PrimaryButton(
                                                text: _isLoading
                                                    ? "Creation..."
                                                    : "Créer un compte étudiant",
                                                icon: Icons
                                                    .person_add_alt_1_rounded,
                                                onPressed: _isLoading
                                                    ? null
                                                    : _submit,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Text(
                                              "Déjà un compte ? ",
                                              style: AppTextStyles.style(
                                                color: AppColors.hexFF64748B,
                                                fontWeight: FontWeight.w700,
                                                fontFamily: 'Inter',
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text(
                                                "Se connecter",
                                                style: AppTextStyles.style(
                                                  fontWeight: FontWeight.w900,
                                                  fontFamily: 'Inter',
                                                  color: AppColors.hexFF2563EB,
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
                              const SizedBox(height: 10),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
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
            shape: RoundedRectangleBorder(borderRadius: AppRadius.circular(40)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const AppTextStyles.style(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.white,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                flex: 0,
                child: Icon(icon, color: AppColors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
