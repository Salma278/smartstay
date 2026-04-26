class ErrorFormatter {
  ErrorFormatter._();

  static String message(
    Object? error, {
    String fallback = 'Une erreur est survenue. Réessaie dans un instant.',
  }) {
    final raw = error?.toString().replaceFirst('Exception: ', '').trim() ?? '';
    if (raw.isEmpty) {
      return fallback;
    }

    if (raw.startsWith('{status:') || raw.contains('BadRequestError')) {
      final extracted = _extractMessage(raw);
      return extracted ?? fallback;
    }

    return raw;
  }

  static String? _extractMessage(String raw) {
    final match = RegExp(r'message:\s*([^,}]+)').firstMatch(raw);
    if (match == null) {
      return null;
    }

    final message = match.group(1)?.trim();
    if (message == null || message.isEmpty) {
      return null;
    }

    if (message.contains('type must be one of the following values')) {
      return 'Le backend doit être redémarré pour prendre la nouvelle configuration en compte.';
    }

    return message;
  }
}
