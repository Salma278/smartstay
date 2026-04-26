import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/admin/domain/usecases/admin_login_usecase.dart';
import 'package:smartstay/core/constants/app_color.dart';

class AdminLoginPage extends StatefulWidget {
  AdminLoginPage({super.key, AdminLoginUseCase? adminLoginUseCase})
    : _adminLoginUseCase =
          adminLoginUseCase ?? InjectionContainer.I.admin.adminLoginUseCase;

  final AdminLoginUseCase _adminLoginUseCase;

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  bool _showPassword = false;
  bool _rememberMe = true;
  bool _isLoading = false;

  bool _isValidEmail(String value) {
    return RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(value.trim());
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final session = await widget._adminLoginUseCase(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text.trim(),
      );

      if (!mounted) return;

      if (session == null || !session.isAdmin) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Accès réservé aux administrateurs')),
        );
        return;
      }

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/admin/dashboard',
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
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.hexFFF2F4F8,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const AppSpacingInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 680),
              padding: const AppSpacingInsets.symmetric(horizontal: 34, vertical: 30),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: AppRadius.circular(22),
                boxShadow: const [
                  AppShadows.custom(
                    color: AppColors.hex14000000,
                    blurRadius: 22,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.home_work_outlined,
                          color: AppColors.hexFF2F67E8,
                          size: 40,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: TextSpan(
                                style: AppTextStyles.style(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.hexFF1B2A49,
                                ),
                                children: [
                                  TextSpan(
                                    text: 'Smart',
                                    style: AppTextStyles.style(color: AppColors.hexFF2F67E8),
                                  ),
                                  TextSpan(text: 'Stay'),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Admin Panel',
                              style: AppTextStyles.style(
                                fontSize: 16,
                                color: AppColors.hexFF6D7C98,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),
                    const Center(
                      child: Text(
                        'Connexion Admin',
                        style: AppTextStyles.style(
                          fontSize: 28,
                          color: AppColors.hexFF162746,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Center(
                      child: Text(
                        'Accédez à votre espace administrateur SmartStay',
                        style: AppTextStyles.style(
                          fontSize: 18,
                          color: AppColors.hexFF7D8DAB,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 34),
                    const SizedBox(height: 8),
                    Row(
                      children: const [
                        Expanded(child: Divider(color: AppColors.hexFFDCE5F2)),
                        Padding(
                          padding: AppSpacingInsets.symmetric(horizontal: 12),
                          child: Text(
                            'ou avec email',
                            style: AppTextStyles.style(
                              color: AppColors.hexFF8796B2,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: AppColors.hexFFDCE5F2)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _inputField(
                      controller: _emailCtrl,
                      icon: Icons.mail_outline_rounded,
                      hint: 'Email admin',
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        final v = (value ?? '').trim();
                        if (v.isEmpty) return 'Email obligatoire';
                        if (!_isValidEmail(v)) return 'Email invalide';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    _inputField(
                      controller: _passCtrl,
                      icon: Icons.lock_outline_rounded,
                      hint: 'Mot de passe',
                      obscureText: !_showPassword,
                      validator: (value) {
                        final v = (value ?? '').trim();
                        if (v.isEmpty) return 'Mot de passe obligatoire';
                        if (v.length < 8) return 'Minimum 8 caractères';
                        return null;
                      },
                      suffix: IconButton(
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.hexFF8392AF,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              activeColor: AppColors.hexFF2F67E8,
                              onChanged: (_) =>
                                  setState(() => _rememberMe = !_rememberMe),
                            ),
                            const Text(
                              'Se souvenir de moi',
                              style: AppTextStyles.style(
                                fontSize: 16,
                                color: AppColors.hexFF314565,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () {},
                          child: const Text(
                            'Mot de passe oublié ?',
                            style: AppTextStyles.style(
                              color: AppColors.hexFF2F67E8,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _login,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.hexFF2F67E8,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.circular(12),
                          ),
                        ),
                        icon: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: AppColors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.lock_outline_rounded,
                                color: AppColors.white,
                              ),
                        label: Text(
                          _isLoading ? 'Connexion...' : 'Se connecter',
                          style: const AppTextStyles.style(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 36),
                    Center(
                      child: Wrap(
                        children: const [
                          Text(
                            'Vous n\'avez pas de compte ? ',
                            style: AppTextStyles.style(
                              fontSize: 16,
                              color: AppColors.hexFF7A89A6,
                            ),
                          ),
                          Text(
                            'Contactez le super admin',
                            style: AppTextStyles.style(
                              fontSize: 16,
                              color: AppColors.hexFF2F67E8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffix,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      style: const AppTextStyles.style(fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const AppTextStyles.style(color: AppColors.hexFF95A3BC, fontSize: 16),
        prefixIcon: Icon(icon, color: AppColors.hexFF8392AF, size: 22),
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: AppRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.hexFFDCE5F2, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.hexFFDCE5F2, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.hexFF2F67E8, width: 1.8),
        ),
      ),
    );
  }
}

