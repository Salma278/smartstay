/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Widgets admin reutilisables: blocs UI prets a integrer dans plusieurs pages.
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Ouvre une fenetre de refus "premium" (animation + blur arriere-plan).
// Retourne le motif saisi, ou null si annulation.
Future<String?> showRejectLogementDialog(BuildContext context) {
  return showGeneralDialog<String>(
    context: context,
    barrierLabel: 'Fermer',
    barrierDismissible: true,
    barrierColor: AppColors.transparent,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogContext, _, secondary) => const _RejectDialog(),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      // Petite animation d'apparition: fade + zoom doux.
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.95, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

// Widget prive de support: factorise une partie de l'interface.
class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _RejectDialogState extends State<_RejectDialog> {
  // Champ principal: motif obligatoire du refus.
  final TextEditingController _reasonCtrl = TextEditingController();
  // Focus dedie pour gerer le style actif du champ.
  final FocusNode _reasonFocus = FocusNode();

  // _touched sert a afficher l'erreur seulement apres interaction utilisateur.
  bool _touched = false;
  // Bloque les doubles clics pendant la soumission.
  bool _submitting = false;

  @override
  // Nettoyage des objets UI.
  void dispose() {
    _reasonCtrl.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  // Valide et renvoie le motif a la page appelante.
  void _confirm() {
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty || _submitting) return;

    setState(() => _submitting = true);
    Navigator.of(context).pop(reason);
  }

  @override
  // Construit la modale complete (raccourci clavier, overlay, formulaire, actions).
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trimmed = _reasonCtrl.text.trim();
    final hasError = _touched && trimmed.isEmpty;
    final focused = _reasonFocus.hasFocus;

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        // Touche Echap: fermeture rapide de la fenetre.
        SingleActivator(LogicalKeyboardKey.escape): const DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (intent) {
              if (_submitting) return null;
              // maybePop evite une exception si la route n'est plus presente.
              Navigator.of(context).maybePop();
              return null;
            },
          ),
        },
        child: FocusTraversalGroup(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  // Clic hors modale = annuler (si pas en cours de soumission).
                  onTap: _submitting ? null : () => Navigator.of(context).pop(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                    child: Container(color: const Color.fromRGBO(0, 0, 0, 0.4)),
                  ),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Material(
                    color: AppColors.transparent,
                    child: Container(
                      margin: const AppSpacingInsets.all(24),
                      padding: const AppSpacingInsets.fromLTRB(24, 20, 24, 20),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: AppRadius.circular(18),
                        boxShadow: const [
                          AppShadows.custom(
                            color: AppColors.hex330F172A,
                            blurRadius: 34,
                            offset: Offset(0, 18),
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
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppColors.hexFFFEE2E2,
                                  borderRadius: AppRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.hexFFDC2626,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Refuser ce logement',
                                  style: AppTextStyles.style(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.hexFF0F172A,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Fermer',
                                onPressed: _submitting
                                    ? null
                                    : () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          Container(
                            width: double.infinity,
                            margin: const AppSpacingInsets.only(top: 8),
                            padding: const AppSpacingInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.hexFFFFF1F2,
                              borderRadius: AppRadius.circular(12),
                              border: Border.all(color: AppColors.hexFFFDA4AF),
                            ),
                            child: const Text(
                              'Cette action est irréversible.',
                              style: AppTextStyles.style(
                                fontSize: 13,
                                color: AppColors.hexFF9F1239,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Motif du refus (obligatoire)',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.hexFF1E293B,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.circular(12),
                              boxShadow: focused
                                  ? [
                                      AppShadows.custom(
                                        color: hasError
                                            ? AppColors.hex33DC2626
                                            : AppColors.hex332563EB,
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                              child: TextField(
                              controller: _reasonCtrl,
                              focusNode: _reasonFocus,
                              autofocus: true,
                              minLines: 3,
                              maxLines: 4,
                              onChanged: (_) => setState(() => _touched = true),
                              decoration: InputDecoration(
                                hintText:
                                    'Ex: logement non conforme, informations incorrectes...',
                                errorText: hasError
                                    ? 'Le motif est obligatoire'
                                    : null,
                                filled: true,
                                fillColor: AppColors.white,
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: AppColors.hexFFE5E7EB,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: AppRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: hasError
                                        ? AppColors.hexFFDC2626
                                        : AppColors.hexFFE5E7EB,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: AppRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: hasError
                                        ? AppColors.hexFFDC2626
                                        : AppColors.hexFF2563EB,
                                    width: 1.5,
                                  ),
                                ),
                                isDense: true,
                                contentPadding:
                                    const AppSpacingInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _submitting
                                      ? null
                                      : () => Navigator.of(context).pop(),
                                  style:
                                      OutlinedButton.styleFrom(
                                        foregroundColor: const Color(
                                          0xFF475569,
                                        ),
                                        side: const BorderSide(
                                          color: AppColors.hexFFCBD5E1,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadius.circular(12),
                                        ),
                                        padding:
                                            const AppSpacingInsets.symmetric(
                                              vertical: 12,
                                            ),
                                      ).copyWith(
                                        overlayColor:
                                            WidgetStateProperty.resolveWith(
                                              (states) =>
                                                  states.contains(
                                                    WidgetState.hovered,
                                                  )
                                                  ? AppColors.hex140F172A
                                                  : null,
                                            ),
                                      ),
                                  child: const Text('Annuler'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: AppRadius.circular(12),
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        AppColors.hexFFEF4444,
                                        AppColors.hexFFB91C1C,
                                      ],
                                    ),
                                  ),
                                  child: FilledButton.icon(
                                    // Desactive tant que le champ est vide.
                                    onPressed: (trimmed.isEmpty || _submitting)
                                        ? null
                                        : _confirm,
                                    style:
                                        FilledButton.styleFrom(
                                          backgroundColor:
                                              AppColors.transparent,
                                          disabledBackgroundColor: const Color(
                                            0xFFE2E8F0,
                                          ),
                                          shadowColor: AppColors.transparent,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: AppRadius.circular(
                                              12,
                                            ),
                                          ),
                                          padding:
                                              const AppSpacingInsets.symmetric(
                                                vertical: 12,
                                              ),
                                        ).copyWith(
                                          overlayColor:
                                              WidgetStateProperty.resolveWith(
                                                (states) =>
                                                    states.contains(
                                                      WidgetState.pressed,
                                                    )
                                                    ? AppColors.hex22000000
                                                    : states.contains(
                                                        WidgetState.hovered,
                                                      )
                                                    ? AppColors.hex14000000
                                                    : null,
                                              ),
                                        ),
                                    icon: _submitting
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.block_rounded,
                                            size: 18,
                                          ),
                                    label: const Text('Refuser le logement'),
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
            ],
          ),
        ),
      ),
    );
  }
}
