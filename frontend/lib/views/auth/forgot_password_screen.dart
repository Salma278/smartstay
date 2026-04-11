import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/utils/validators.dart';
import 'package:smartstay/widgets/buttons/primary_button.dart';
import 'package:smartstay/widgets/cards/app_card.dart';
import 'package:smartstay/widgets/inputs/app_password_field.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  int _step = 0;
  bool _loading = false;

  final _emailKey = GlobalKey<FormState>();
  final _codeKey = GlobalKey<FormState>();
  final _resetKey = GlobalKey<FormState>();

  final _emailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _hideConfirm = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<bool> _sendResetCode(String email) async {
    await Future.delayed(const Duration(milliseconds: 700));
    return true;
  }

  Future<bool> _verifyCode(String email, String code) async {
    await Future.delayed(const Duration(milliseconds: 600));
    return code.trim().length == 6;
  }

  Future<bool> _resetPassword(String email, String code, String newPass) async {
    await Future.delayed(const Duration(milliseconds: 700));
    return true;
  }

  String get _title {
    if (_step == 0) return "Mot de passe oublié";
    if (_step == 1) return "Vérifier le code";
    return "Nouveau mot de passe";
  }

  String get _subtitle {
    if (_step == 0) {
      return "Entre ton email et on t’enverra un code de vérification.";
    }
    if (_step == 1) {
      return "Entre le code reçu par email (6 chiffres).";
    }
    return "Choisis un nouveau mot de passe sécurisé.";
  }

  void _backStep() {
    if (_loading) return;
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() => _step -= 1);
    }
  }

  Future<void> _onSendCode() async {
    FocusScope.of(context).unfocus();
    if (!(_emailKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    final ok = await _sendResetCode(_emailCtrl.text.trim());
    setState(() => _loading = false);

    if (!mounted) return;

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
  }

  Future<void> _onVerifyCode() async {
    FocusScope.of(context).unfocus();
    if (!(_codeKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    final ok = await _verifyCode(_emailCtrl.text.trim(), _codeCtrl.text.trim());
    setState(() => _loading = false);

    if (!mounted) return;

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
  }

  Future<void> _onResetPassword() async {
    FocusScope.of(context).unfocus();
    if (!(_resetKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    final ok = await _resetPassword(
      _emailCtrl.text.trim(),
      _codeCtrl.text.trim(),
      _newPassCtrl.text.trim(),
    );
    setState(() => _loading = false);

    if (!mounted) return;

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
                padding: EdgeInsets.fromLTRB(0, 0, 0, bottomInset + 16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          IconButton(
                            onPressed: _backStep,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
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
                          AppSettings.logoPath,
                          height: 100,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          _subtitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.2,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      AppCard(
                        radius: 22,
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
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
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 10),
            AppTextField(
              controller: _emailCtrl,
              hint: "Numéro mobile ou e-mail",
              prefixIcon: Icons.email_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              text: _loading ? "Envoi..." : "Envoyer le code",
              icon: Icons.send_rounded,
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
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 10),
            AppTextField(
              controller: _codeCtrl,
              hint: "6 chiffres",
              prefixIcon: Icons.verified_rounded,
              keyboardType: TextInputType.number,
              validator: (value) {
                final v = (value ?? "").trim();
                if (v.isEmpty) return "Code obligatoire";
                if (v.length != 6) return "Code doit être 6 chiffres";
                return null;
              },
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              text: _loading ? "Vérification..." : "Vérifier",
              icon: Icons.check_circle_rounded,
              onPressed: _loading ? null : _onVerifyCode,
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: _loading ? null : _onSendCode,
                child: const Text(
                  "Renvoyer le code",
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Inter',
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Form(
      key: _resetKey,
      child: Column(
        key: const ValueKey("step2"),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Nouveau mot de passe",
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 10),
          AppPasswordField(
            controller: _newPassCtrl,
            hint: "••••••••",
            validator: Validators.strongPassword,
          ),
          const SizedBox(height: 14),
          const Text(
            "Confirmer mot de passe",
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFamily: 'Inter',
            ),
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _confirmCtrl,
            hint: "••••••••",
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _hideConfirm,
            validator: (value) =>
                Validators.confirmPassword(value, _newPassCtrl.text.trim()),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _hideConfirm = !_hideConfirm),
              icon: Icon(
                _hideConfirm
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                color: const Color(0xFF9CA3AF),
              ),
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            text: _loading ? "Enregistrement..." : "Enregistrer",
            icon: Icons.save_rounded,
            onPressed: _loading ? null : _onResetPassword,
          ),
        ],
      ),
    );
  }
}
