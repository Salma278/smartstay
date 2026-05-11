//formate les erreurs en extrayant et nettoyant les messages pour afficher des retours utilisateurs clairs et compréhensibles.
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
  }//Cette méthode prend une erreur, convertit en string, nettoie le message en supprimant les préfixes inutiles, et essaie d’extraire un message plus clair si le format de l’erreur correspond à certains patterns (ex: erreurs de requête). Si elle ne peut pas extraire un message clair, elle retourne un message de fallback générique.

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
  }//cette fonction utilise une expression régulière pour extraire le contenu du champ "message" dans une chaîne d’erreur brute. Elle vérifie ensuite si le message contient un texte spécifique lié à une erreur de configuration, et retourne un message plus compréhensible pour l’utilisateur. Si elle ne trouve pas de message ou si le message est vide, elle retourne null.
}
