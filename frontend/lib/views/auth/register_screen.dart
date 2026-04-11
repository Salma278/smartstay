import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/utils/validators.dart';
import 'package:smartstay/widgets/buttons/primary_button.dart';
import 'package:smartstay/widgets/cards/app_card.dart';
import 'package:smartstay/widgets/inputs/app_password_field.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';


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

  bool _hideConfirm = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();

    if (_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Compte créé ✅ (demo)")));
      Navigator.pop(context);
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(0, 0, 0, bottomInset + 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () => Navigator.pop(context),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const Expanded(
                                    child: Text(
                                      "Créer un compte",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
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
                              Expanded(
                                child: Center(
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Image.asset(
                                          AppSettings.logoPath,
                                          height: 100,
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.high,
                                        ),
                                        const SizedBox(height: 10),
                                        const Text(
                                          "Inscris-toi et commence à trouver ton logement étudiant.",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            height: 1.2,
                                            color: Color(0xFF64748B),
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        AppCard(
                                          radius: 22,
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            18,
                                            16,
                                            16,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                "Nom complet",
                                                style: TextStyle(
                                                  color: Color(0xFF0F172A),
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              AppTextField(
                                                controller: _nameCtrl,
                                                hint: "Nom complet",
                                                prefixIcon:
                                                    Icons.person_rounded,
                                                validator: (value) {
                                                  final v = (value ?? "")
                                                      .trim();
                                                  if (v.isEmpty)
                                                    return "Nom obligatoire";
                                                  if (v.length < 3)
                                                    return "Min 3 caractères";
                                                  return null;
                                                },
                                              ),
                                              const SizedBox(height: 14),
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
                                                keyboardType:
                                                    TextInputType.emailAddress,
                                                validator: Validators.email,
                                              ),
                                              const SizedBox(height: 14),
                                              const Text(
                                                "Mot de passe",
                                                style: TextStyle(
                                                  color: Color(0xFF0F172A),
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  fontFamily: 'Inter',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              AppPasswordField(
                                                controller: _passCtrl,
                                                hint: "••••••••",
                                                validator:
                                                    Validators.strongPassword,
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
                                                prefixIcon:
                                                    Icons.lock_outline_rounded,
                                                obscureText: _hideConfirm,
                                                validator: (value) =>
                                                    Validators.confirmPassword(
                                                      value,
                                                      _passCtrl.text.trim(),
                                                    ),
                                                suffixIcon: IconButton(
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
                                              const SizedBox(height: 16),
                                              PrimaryButton(
                                                text: "Créer un compte",
                                                icon: Icons
                                                    .person_add_alt_1_rounded,
                                                onPressed: _submit,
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
                                              style: TextStyle(
                                                color: Color(0xFF64748B),
                                                fontWeight: FontWeight.w700,
                                                fontFamily: 'Inter',
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text(
                                                "Se connecter",
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontFamily: 'Inter',
                                                  color: Color(0xFF2563EB),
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
