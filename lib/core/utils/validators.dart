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
