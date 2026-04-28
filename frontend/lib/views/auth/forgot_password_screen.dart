import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/password_policy.dart';
import 'package:smartstay/model/auth/domain/usecases/reset_password_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/send_reset_code_use_case.dart';
import 'package:smartstay/model/auth/domain/usecases/verify_reset_code_use_case.dart';

import '../../core/constants/app_color.dart';
import '../../core/theme/app_decoration.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // étape actuelle :
  // 0 = email
  // 1 = code
  // 2 = nouveau mot de passe
  int _step = 0;
  bool _loading = false; // variable pour afficher un chargement
  // variable pour afficher un chargement
  final _emailKey = GlobalKey<FormState>();
  final _codeKey = GlobalKey<FormState>();
  final _resetKey = GlobalKey<FormState>();
  // contrôleurs des champs texte
  final _emailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  late final SendResetCodeUseCase _sendResetCodeUseCase =
      InjectionContainer.I.auth.sendResetCodeUseCase;
  late final VerifyResetCodeUseCase _verifyResetCodeUseCase =
      InjectionContainer.I.auth.verifyResetCodeUseCase;
  late final ResetPasswordUseCase _resetPasswordUseCase =
      InjectionContainer.I.auth.resetPasswordUseCase;
  // contrôleurs des champs texte
  bool _hideNew = true;
  bool _hideConfirm = true;

  @override
  void dispose() {
    // libération des contrôleurs
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  bool _isValidEmail(String v) {
    // vérification du format email
    return RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(v.trim());
  }

  bool _isStrongPassword(String v) {
    return PasswordPolicy.isValid(v);
  }

  // simulation envoi code
  Future<bool> _sendResetCode(String email) async {
    return _sendResetCodeUseCase(email);
  }

  // simulation verification code
  Future<bool> _verifyCode(String email, String code) async {
    return _verifyResetCodeUseCase(email: email, code: code);
  }

  // simulation reset mot de passe
  Future<bool> _resetPassword(String email, String code, String newPass) async {
    return _resetPasswordUseCase(
      email: email,
      code: code,
      newPassword: newPass,
    );
  }

  // titre selon l'étape
  String get _title {
    if (_step == 0 && kIsWeb) return "Récupération du compte";
    if (_step == 0) return "Mot de passe oublié";
    if (_step == 1) return "Vérifier le code";
    return "Nouveau mot de passe";
  }

  // sous titre selon l'étape
  String get _subtitle {
    if (_step == 0) {
      if (kIsWeb) {
        return "Entre ton email pour recevoir un code de vérification sécurisé";
      }
      return "Entre ton email et on t’enverra un code de vérification.";
    }
    if (_step == 1) {
      return "Entre le code reçu par email (6 chiffres).";
    }
    return "Choisis un nouveau mot de passe sécurisé.";
  }

  // bouton retour
  void _backStep() {
    if (_loading) return;
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() => _step -= 1);
    }
  }

  // envoyer code
  Future<void> _onSendCode() async {
    FocusScope.of(context).unfocus();
    if (!(_emailKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      final ok = await _sendResetCode(_emailCtrl.text.trim());
      if (!mounted) return;
      setState(() => _loading = false);

      if (ok) {
        setState(() => _step = 1);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Code envoyé ✅")));
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Erreur d’envoi ❌")));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  // verifier code
  Future<void> _onVerifyCode() async {
    FocusScope.of(context).unfocus();
    if (!(_codeKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      final ok = await _verifyCode(
        _emailCtrl.text.trim(),
        _codeCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _loading = false);

      if (ok) {
        setState(() => _step = 2);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Code vérifié ✅")));
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Code invalide ❌")));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  // enregistrer nouveau mot de passe
  Future<void> _onResetPassword() async {
    FocusScope.of(context).unfocus();
    if (!(_resetKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      final ok = await _resetPassword(
        _emailCtrl.text.trim(),
        _codeCtrl.text.trim(),
        _newPassCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _loading = false);

      if (ok) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Mot de passe modifié ✅")));
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Erreur ❌")));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  // style des champs de saisie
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
      contentPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: kIsWeb ? 18 : 14,
      ),
      border: OutlineInputBorder(
        borderRadius: AppRadius.circular(kIsWeb ? 12 : 17),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(kIsWeb ? 12 : 17),
        borderSide: const BorderSide(color: AppColors.softBorder, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(kIsWeb ? 12 : 17),
        borderSide: const BorderSide(color: AppColors.seed, width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return _buildWebLayout(context);
    }
    return _buildMobileLayout(context);
  }

  Widget _buildWebLayout(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SizedBox.expand(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.hexFFEAF1FF, AppColors.white],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: AppSpacingInsets.fromLTRB(
                  24,
                  20,
                  24,
                  bottomInset + 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.of(context).size.height - 80,
                  ),
                  child: Center(
                    child: Container(
                      width: 760,
                      padding: const AppSpacingInsets.all(30),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(16),
                        boxShadow: const [
                          AppShadows.custom(
                            color: AppColors.hex14000000,
                            blurRadius: 20,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const AppSpacingInsets.all(4),
                                decoration: BoxDecoration(
                                  borderRadius: AppRadius.circular(16),
                                  boxShadow: [
                                    AppShadows.custom(
                                      color: AppColors.hexFF2F67E8.withValues(
                                        alpha: 0.20,
                                      ),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: AppRadius.circular(14),
                                  child: Image.asset(
                                    'assets/logo.jpeg',
                                    width: 62,
                                    height: 62,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    RichText(
                                      text: const TextSpan(
                                        style: AppTextStyles.style(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.hexFF162746,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: 'Smart',
                                            style: AppTextStyles.style(
                                              color: AppColors.hexFF2F67E8,
                                            ),
                                          ),
                                          TextSpan(text: 'Stay'),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Système intelligent de gestion immobilière',
                                      style: AppTextStyles.style(
                                        fontSize: 14.5,
                                        color: AppColors.hexFF64748B,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              IconButton(
                                onPressed: _backStep,
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: AppColors.hexFF0F172A,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  _title,
                                  textAlign: TextAlign.center,
                                  style: const AppTextStyles.style(
                                    color: AppColors.hexFF0F172A,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 48),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Center(
                            child: Text(
                              _subtitle,
                              textAlign: TextAlign.center,
                              style: const AppTextStyles.style(
                                fontSize: 15.5,
                                height: 1.3,
                                color: AppColors.hexFF64748B,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Inter',
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: _buildStep(),
                          ),
                        ],
                      ),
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

  Widget _buildMobileLayout(BuildContext context) {
    final bottomInset = MediaQuery.of(
      context,
    ).viewInsets.bottom; //  // hauteur du clavier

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
                padding: AppSpacingInsets.fromLTRB(0, 0, 0, bottomInset + 16),
                child: Padding(
                  padding: const AppSpacingInsets.symmetric(horizontal: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      // barre du haut avec bouton retour / revient a la page apres
                      Row(
                        children: [
                          IconButton(
                            onPressed: _backStep,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppColors.hexFF0F172A,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _title,
                              textAlign: TextAlign.center,
                              style: const AppTextStyles.style(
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
                      const SizedBox(height: 1),
                      Center(
                        child: Image.asset(
                          "assets/logo.jpeg",
                          height: 100,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // description de l'étape
                      Center(
                        child: Text(
                          _subtitle,
                          textAlign: TextAlign.center,
                          style: const AppTextStyles.style(
                            fontSize: 14.5,
                            height: 1.2,
                            color: AppColors.hexFF64748B,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      // carte contenant le formulaire
                      _GlassCard(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: _buildStep(),
                        ),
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
    );
  }

  Widget _buildStep() {
    if (_step == 0) {
      return Form(
        key: _emailKey,
        child: Column(
          key: const ValueKey("step0"),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                final v = (value ?? "").trim();
                if (v.isEmpty) return "Email obligatoire";
                if (!_isValidEmail(v)) return "Email invalide";
                return null;
              },
              decoration: _decoration(
                hint: "Numéro mobile ou e-mail",
                icon: Icons.email_rounded,
              ),
            ),
            const SizedBox(height: 16),
            _PrimaryButton(
              text: "Envoyer le code",
              icon: Icons.send_rounded,
              loading: _loading,
              onPressed: _loading ? null : _onSendCode,
            ),
          ],
        ),
      );
    }

    if (_step == 1) {
      return Form(
        key: _codeKey,
        child: Column(
          key: const ValueKey("step1"),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Code",
              style: AppTextStyles.style(
                color: AppColors.hexFF0F172A,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _codeCtrl,
              keyboardType: TextInputType.number,
              validator: (value) {
                final v = (value ?? "").trim();
                if (v.isEmpty) return "Code obligatoire";
                if (v.length != 6) return "Code doit être 6 chiffres";
                return null;
              },
              decoration: _decoration(
                hint: "6 chiffres",
                icon: Icons.verified_rounded,
              ),
            ),
            const SizedBox(height: 16),
            _PrimaryButton(
              text: "Vérifier",
              icon: Icons.check_circle_rounded,
              loading: _loading,
              onPressed: _loading ? null : _onVerifyCode,
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: _loading ? null : _onSendCode,
                child: const Text(
                  "Renvoyer le code",
                  style: AppTextStyles.style(
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Inter',
                    color: AppColors.hexFF2563EB,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    // Création d'un formulaire pour réinitialiser le mot de passe
    return Form(
      key: _resetKey, //// clé du formulaire utilisée pour la validation
      child: Column(
        key: const ValueKey(
          "step2",
        ), // clé pour identifier cette étape (utile pour animations ou transitions)
        crossAxisAlignment:
            CrossAxisAlignment.start, // aligne les éléments à gauche
        children: [
          // Titre du champ "nouveau mot de passe"
          const Text(
            "Nouveau mot de passe",
            style: AppTextStyles.style(
              color: AppColors.hexFF0F172A,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 10), // espace vertical
          TextFormField(
            // Champ pour saisir le nouveau mot de passe
            controller:
                _newPassCtrl, // controller pour récupérer le texte saisi
            obscureText: _hideNew, // permet de cacher le mot de passe
            // fonction de validation du champ
            validator: (value) {
              final v = (value ?? "").trim(); // supprime les espaces
              if (v.isEmpty) return "Mot de passe obligatoire";
              // vérifie si le mot de passe est sécurisé
              if (!_isStrongPassword(v)) {
                return PasswordPolicy.errorMessage;
              }
              return null;
            },
            // décoration visuelle du champ
            decoration: _decoration(
              hint: "••••••••",
              icon: Icons.lock_rounded,
              // bouton pour afficher / cacher le mot de passe
              suffix: IconButton(
                onPressed: () => setState(() => _hideNew = !_hideNew),
                icon: Icon(
                  _hideNew
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: AppColors.hexFF9CA3AF,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Titre du champ confirmation mot de passe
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
          // Champ confirmation du mot de passe
          TextFormField(
            controller: _confirmCtrl, // controller pour confirmation
            obscureText: _hideConfirm, // cacher le texte
            validator: (value) {
              final v = (value ?? "").trim();
              if (v.isEmpty) return "Confirmation obligatoire";
              // vérifie si les deux mots de passe sont identiques
              if (v != _newPassCtrl.text.trim()) {
                return "Les mots de passe ne correspondent pas";
              }
              return null;
            },
            decoration: _decoration(
              hint: "••••••••",
              icon: Icons.lock_outline_rounded,
              suffix: IconButton(
                onPressed: () => setState(() => _hideConfirm = !_hideConfirm),
                icon: Icon(
                  _hideConfirm
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: AppColors.hexFF9CA3AF,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _PrimaryButton(
            text: "Enregistrer",
            icon: Icons.save_rounded,
            loading: _loading,
            onPressed: _loading ? null : _onResetPassword,
          ),
        ],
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

// Widget bouton principal personnalisé
class _PrimaryButton extends StatefulWidget {
  const _PrimaryButton({
    required this.text,
    required this.icon,
    required this.onPressed,
    this.loading = false,
  });

  final String text;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  State<_PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<_PrimaryButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final radius = kIsWeb ? 12.0 : 40.0;
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: AppRadius.circular(radius),
            gradient: const LinearGradient(
              colors: [AppColors.hexFF1E4ED8, AppColors.hexFF3B82F6],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: _hovered && kIsWeb
                ? [
                    AppShadows.custom(
                      color: AppColors.hex332563EB,
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : AppDecoration.authButtonShadow,
          ),
          child: ElevatedButton(
            onPressed: widget.onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.transparent,
              shadowColor: AppColors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.circular(radius),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.loading ? "Chargement..." : widget.text,
                  style: const AppTextStyles.style(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppColors.white,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(width: 10),
                if (widget.loading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.white,
                    ),
                  )
                else
                  Icon(widget.icon, color: AppColors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
