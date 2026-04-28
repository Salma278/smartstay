class PasswordPolicy {
  static const String errorMessage =
      'Min 8 caractères, 1 majuscule, 1 chiffre, 1 caractère spécial (/ ou *)';

  static bool isValid(String value) {
    final password = value.trim();
    if (password.length < 8) return false;
    if (!RegExp(r'[A-Z]').hasMatch(password)) return false;
    if (!RegExp(r'\d').hasMatch(password)) return false;
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(password)) return false;
    return true;
  }
}
