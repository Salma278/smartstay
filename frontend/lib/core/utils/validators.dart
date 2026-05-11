//Ce code vérifie qu’un champ n’est pas vide et retourne un message d’erreur si nécessaire.
class Validators {
  static String? requiredField(
    String? value, {
    String message = 'Champ requis',
  }) {
    if (value == null || value.trim().isEmpty) {
      return message;
    }
    return null;
  }
}
