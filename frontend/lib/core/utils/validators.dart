class Validators {
  static String? email(String? value) {
    final v = (value ?? "").trim();

    if (v.isEmpty) return "Email obligatoire";

    final regex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$');

    if (!regex.hasMatch(v)) return "Email invalide";

    return null;
  }

  static String? password(String? value) {
    final v = (value ?? "").trim();

    if (v.isEmpty) return "Mot de passe obligatoire";
    if (v.length < 8) return "Minimum 8 caractères";

    return null;
  }

  static String? strongPassword(String? value) {
    final v = (value ?? "").trim();

    if (v.isEmpty) return "Mot de passe obligatoire";

    final hasMin = v.length >= 8;
    final hasUpper = RegExp(r'[A-Z]').hasMatch(v);
    final hasNumber = RegExp(r'\d').hasMatch(v);

    if (!hasMin || !hasUpper || !hasNumber) {
      return "Min 8, 1 Majuscule, 1 chiffre";
    }

    return null;
  }

  static String? requiredField(String? value, String fieldName) {
    if ((value ?? "").trim().isEmpty) {
      return "$fieldName obligatoire";
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value != password) return "Les mots de passe ne correspondent pas";
    return null;
  }
}
