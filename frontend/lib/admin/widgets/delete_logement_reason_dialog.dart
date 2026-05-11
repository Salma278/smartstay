/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Widgets admin reutilisables: blocs UI prets a integrer dans plusieurs pages.
import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Liste courte de motifs proposes pour accelerer la moderation.
// "Autre" permet de saisir un motif personnalise.
const List<String> _deleteReasons = <String>[
  'Photos non claires',
  'Informations incorrectes',
  'Deja loue',
  'Contenu inapproprie',
  'Autre',
];

// Point d'entree reutilisable: ouvre la pop-up et renvoie le motif choisi.
Future<String?> showDeleteLogementReasonDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _DeleteLogementReasonDialog(),
  );
}

// Widget prive de support: factorise une partie de l'interface.
class _DeleteLogementReasonDialog extends StatefulWidget {
  const _DeleteLogementReasonDialog();

  @override
  State<_DeleteLogementReasonDialog> createState() =>
      _DeleteLogementReasonDialogState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _DeleteLogementReasonDialogState
    extends State<_DeleteLogementReasonDialog> {
  // Valeur initiale = premier motif de la liste.
  String _selectedReason = _deleteReasons.first;
  // Champ texte utilise seulement quand l'admin choisit "Autre".
  final TextEditingController _otherReasonCtrl = TextEditingController();

  // Helper de lisibilite: evite de reecrire la condition partout.
  bool get _isOtherReason => _selectedReason == 'Autre';

  @override
  // Nettoyage du controller pour eviter les fuites memoire.
  void dispose() {
    _otherReasonCtrl.dispose();
    super.dispose();
  }

  // Valide puis retourne le motif final a l'appelant.
  // Si "Autre" est selectionne, on prend le texte libre saisi.
  void _confirm() {
    final customReason = _otherReasonCtrl.text.trim();
    final reason = _isOtherReason ? customReason : _selectedReason;
    if (reason.isEmpty) {
      // On ne ferme pas la fenetre si aucun motif reel n'est fourni.
      return;
    }
    // Renvoie la valeur au caller (page de moderation).
    Navigator.of(context).pop(reason);
  }

  @override
  // UI simple et rapide: radio list + champ conditionnel + actions.
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Motif de suppression'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: RadioGroup<String>(
            groupValue: _selectedReason,
            onChanged: (value) {
              if (value == null) return;
              setState(() => _selectedReason = value);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ..._deleteReasons.map((reason) {
                  return RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: reason,
                    title: Text(reason),
                  );
                }),
                if (_isOtherReason) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _otherReasonCtrl,
                    autofocus: true,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Precisez le motif',
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _confirm, child: const Text('Continuer')),
      ],
    );
  }
}
