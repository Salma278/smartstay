import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';

const List<String> _deleteReasons = <String>[
  'Photos non claires',
  'Informations incorrectes',
  'Deja loue',
  'Contenu inapproprie',
  'Autre',
];

Future<String?> showDeleteLogementReasonDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _DeleteLogementReasonDialog(),
  );
}

class _DeleteLogementReasonDialog extends StatefulWidget {
  const _DeleteLogementReasonDialog();

  @override
  State<_DeleteLogementReasonDialog> createState() =>
      _DeleteLogementReasonDialogState();
}

class _DeleteLogementReasonDialogState
    extends State<_DeleteLogementReasonDialog> {
  String _selectedReason = _deleteReasons.first;
  final TextEditingController _otherReasonCtrl = TextEditingController();

  bool get _isOtherReason => _selectedReason == 'Autre';

  @override
  void dispose() {
    _otherReasonCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final customReason = _otherReasonCtrl.text.trim();
    final reason = _isOtherReason ? customReason : _selectedReason;
    if (reason.isEmpty) {
      return;
    }
    Navigator.of(context).pop(reason);
  }

  @override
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
        FilledButton(
          onPressed: _confirm,
          child: const Text('Continuer'),
        ),
      ],
    );
  }
}
