/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran de connexion admin SmartStay: authentification et redirection vers le dashboard.
import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/admin/domain/usecases/admin_login_usecase.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Widget page de connexion admin: valide les identifiants puis ouvre le dashboard.
class AdminLoginPage extends StatefulWidget {
  AdminLoginPage({super.key, AdminLoginUseCase? adminLoginUseCase})
    : _adminLoginUseCase =
          adminLoginUseCase ?? InjectionContainer.I.admin.adminLoginUseCase;

  final AdminLoginUseCase _adminLoginUseCase;

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _AdminLoginPageState extends State<AdminLoginPage> {
  // Formulaire et champs principaux.
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passFocusNode = FocusNode();

  // Etats d'interface (visibilite mdp, loading, animations du bouton).
  bool _showPassword = false;
  bool _rememberMe = true;
  bool _isLoading = false;
  bool _isCardVisible = false;
  bool _isButtonHovered = false;
  bool _isButtonPressed = false;
  // Message utilisateur affichable sous les champs.
  String? _authError;

  // Validation locale simple de l'email avant appel backend.
  bool _isValidEmail(String value) {
    return RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(value.trim());
  }

  // Traduit les erreurs techniques en messages clairs pour l'admin.
  String _mapAuthError(String raw) {
    final message = raw.toLowerCase();
    if (message.contains('email') && message.contains('invalide')) {
      return 'Email invalide';
    }
    if (message.contains('identifiants invalides') ||
        message.contains('mot de passe incorrect') ||
        message.contains('incorrect')) {
      return 'Mot de passe incorrect';
    }
    if (message.contains('désactivé')) {
      return 'Compte administrateur désactivé';
    }
    return raw;
  }

  @override
  // Lance l'animation d'apparition de la carte apres le premier rendu.
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _isCardVisible = true);
    });
  }

  // Orchestre la connexion:
  // - validation formulaire
  // - appel use case
  // - verification role admin
  // - navigation vers dashboard
  Future<void> _login() async {
    // Cache le clavier pour une UX plus propre pendant la soumission.
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _authError = null;
    });
    try {
      final session = await widget._adminLoginUseCase(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text.trim(),
      );

      if (!mounted) return;

      if (session == null || !session.isAdmin) {
        setState(() {
          _authError = 'Accès réservé aux administrateurs autorisés';
        });
        return;
      }

      // Redirection securisee: supprime l'historique de navigation precedente.
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/admin/dashboard',
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _authError = _mapAuthError(
          error.toString().replaceFirst('Exception: ', ''),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  // Nettoyage des controllers/focus lors de la fermeture de la page.
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _emailFocusNode.dispose();
    _passFocusNode.dispose();
    super.dispose();
  }

  @override
  // Construit l'interface complete du login admin.
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 760;
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.hexFFEAF1FF, AppColors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const AppSpacingInsets.all(24),
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  tween: Tween<double>(
                    begin: _isCardVisible ? 0 : 0.94,
                    end: _isCardVisible ? 1 : 0.94,
                  ),
                  builder: (context, scale, child) {
                    return AnimatedOpacity(
                      duration: const Duration(milliseconds: 420),
                      opacity: _isCardVisible ? 1 : 0,
                      child: Transform.scale(scale: scale, child: child),
                    );
                  },
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 760),
                    padding: AppSpacingInsets.symmetric(
                      horizontal: isMobile ? 22 : 36,
                      vertical: isMobile ? 24 : 32,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.88),
                      borderRadius: AppRadius.circular(20),
                      border: Border.all(color: AppColors.hexFFE5EAF3),
                      boxShadow: [
                        AppShadows.custom(
                          color: AppColors.hexFF1D4ED8.withValues(alpha: 0.12),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBrandingHeader(isMobile: isMobile),
                          SizedBox(height: isMobile ? 24 : 30),
                          Center(
                            child: Text(
                              'Espace Administrateur',
                              style: AppTextStyles.style(
                                fontSize: isMobile ? 30 : 34,
                                color: AppColors.hexFF162746,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Center(
                            child: Text(
                              'Accès sécurisé à votre plateforme SmartStay',
                              style: AppTextStyles.style(
                                fontSize: 17,
                                color: AppColors.hexFF64748B,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 26),
                          _inputField(
                            controller: _emailCtrl,
                            focusNode: _emailFocusNode,
                            icon: Icons.alternate_email_rounded,
                            hint: 'Entrez votre adresse administrateur',
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              // Verifications de base cote client.
                              final v = (value ?? '').trim();
                              if (v.isEmpty) return 'Email obligatoire';
                              if (!_isValidEmail(v)) return 'Email invalide';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _inputField(
                            controller: _passCtrl,
                            focusNode: _passFocusNode,
                            icon: Icons.lock_outline_rounded,
                            hint: 'Entrez votre mot de passe sécurisé',
                            obscureText: !_showPassword,
                            validator: (value) {
                              // Longueur minimale pour eviter les fautes courantes.
                              final v = (value ?? '').trim();
                              if (v.isEmpty) return 'Mot de passe obligatoire';
                              if (v.length < 8) return 'Minimum 8 caractères';
                              return null;
                            },
                            suffix: IconButton(
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: AppColors.hexFF8392AF,
                              ),
                            ),
                          ),
                          if (_authError != null) ...[
                            // Bandeau d'erreur visible en cas d'echec auth.
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const AppSpacingInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.10),
                                borderRadius: AppRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.error.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Text(
                                _authError!,
                                style: const AppTextStyles.style(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Row(
                                children: [
                                  Checkbox(
                                    value: _rememberMe,
                                    activeColor: AppColors.hexFF2F67E8,
                                    onChanged: (_) => setState(
                                      () => _rememberMe = !_rememberMe,
                                    ),
                                  ),
                                  const Text(
                                    'Se souvenir de moi',
                                    style: AppTextStyles.style(
                                      fontSize: 15.5,
                                      color: AppColors.hexFF314565,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () {
                                  Navigator.pushNamed(context, '/forgot');
                                },
                                child: const Text(
                                  'Mot de passe oublié ?',
                                  style: AppTextStyles.style(
                                    color: AppColors.hexFF2F67E8,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildPrimaryButton(),
                          const SizedBox(height: 12),
                          const Center(
                            child: Text(
                              'Connexion réservée aux administrateurs autorisés',
                              style: AppTextStyles.style(
                                color: AppColors.hexFF64748B,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          const Center(
                            child: Text(
                              'Besoin d’un accès ? Contactez votre administrateur système',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.style(
                                fontSize: 14.5,
                                color: AppColors.hexFF6D7C98,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildBrandingHeader({required bool isMobile}) {
    // Bloc marque/logo.
    return Row(
      children: [
        Container(
          padding: const AppSpacingInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: AppRadius.circular(16),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.hexFF2F67E8.withValues(alpha: 0.20),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.circular(14),
            child: Image.asset(
              'assets/logo.jpeg',
              width: isMobile ? 54 : 62,
              height: isMobile ? 54 : 62,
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
                text: TextSpan(
                  style: AppTextStyles.style(
                    fontSize: isMobile ? 30 : 34,
                    fontWeight: FontWeight.w900,
                    color: AppColors.hexFF162746,
                  ),
                  children: [
                    TextSpan(
                      text: 'Smart',
                      style: AppTextStyles.style(color: AppColors.hexFF2F67E8),
                    ),
                    const TextSpan(text: 'Stay'),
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
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildPrimaryButton() {
    // Bouton principal avec feedback visuel (hover/press/loading).
    final scale = _isButtonPressed ? 0.985 : 1.0;
    return MouseRegion(
      onEnter: (_) => setState(() => _isButtonHovered = true),
      onExit: (_) => setState(() {
        _isButtonHovered = false;
        _isButtonPressed = false;
      }),
      child: GestureDetector(
        onTapDown: _isLoading
            ? null
            : (_) => setState(() => _isButtonPressed = true),
        onTapCancel: _isLoading
            ? null
            : () => setState(() => _isButtonPressed = false),
        onTapUp: _isLoading
            ? null
            : (_) => setState(() => _isButtonPressed = false),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 120),
          scale: scale,
          child: SizedBox(
            width: double.infinity,
            height: 58,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.hexFF2F67E8, AppColors.hexFF1E40AF],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: AppRadius.circular(16),
                boxShadow: [
                  AppShadows.custom(
                    color: AppColors.hexFF1E40AF.withValues(
                      alpha: _isButtonHovered ? 0.34 : 0.24,
                    ),
                    blurRadius: _isButtonHovered ? 20 : 14,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: AppRadius.circular(16),
                  onTap: _isLoading ? null : _login,
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isLoading)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2.1,
                            ),
                          )
                        else
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: AppColors.white,
                            size: 19,
                          ),
                        const SizedBox(width: 10),
                        Text(
                          _isLoading ? 'Connexion...' : 'Se connecter',
                          style: const AppTextStyles.style(
                            color: AppColors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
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
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _inputField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required IconData icon,
    required String hint,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffix,
  }) {
    // Champ reutilisable pour garder un style uniforme sur tous les inputs.
    return AnimatedBuilder(
      animation: focusNode,
      builder: (context, child) {
        final isFocused = focusNode.hasFocus;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: AppColors.white.withValues(alpha: 0.95),
            borderRadius: AppRadius.circular(14),
            border: Border.all(
              color: isFocused ? AppColors.hexFF2F67E8 : AppColors.hexFFDCE5F2,
              width: isFocused ? 1.8 : 1.4,
            ),
            boxShadow: isFocused
                ? [
                    AppShadows.custom(
                      color: AppColors.hexFF2F67E8.withValues(alpha: 0.13),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: TextFormField(
            controller: controller,
            focusNode: focusNode,
            keyboardType: keyboardType,
            obscureText: obscureText,
            validator: validator,
            style: const AppTextStyles.style(fontSize: 16),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const AppTextStyles.style(
                color: AppColors.hexFF95A3BC,
                fontSize: 15.5,
              ),
              prefixIcon: Icon(
                icon,
                color: isFocused
                    ? AppColors.hexFF2F67E8
                    : AppColors.hexFF8392AF,
                size: 21,
              ),
              suffixIcon: suffix,
              filled: true,
              fillColor: Colors.transparent,
              border: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              contentPadding: const AppSpacingInsets.symmetric(
                horizontal: 14,
                vertical: 16,
              ),
            ),
          ),
        );
      },
    );
  }
}
