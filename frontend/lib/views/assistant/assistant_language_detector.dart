/*
 * TUN (Assistant Frontend):
 * - Détection langue utilisateur pour adapter prompt/réponse.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

enum AssistantLanguage {
  french,
  tunisian,
  mixed,
  unknown,
}

class AssistantLanguageDetector {
  static const List<String> _tunisianKeywords = <String>[
    'n7eb',
    'nheb',
    '7abit',
    '3lech',
    'chnowa',
    'shnowa',
    'kifeh',
    'win',
    'fama',
    'ma famech',
    '9rib',
    'b3id',
    'behi',
    'khir',
    '5ir',
    'rkhis',
    'barcha',
    'taw',
    'm3aya',
    'm3ah',
    'kolocation',
    'lel',
    'fama logement',
    'nlawj',
    'nlawej',
    'nlawwej',
    'aaweni',
    'awenni',
    'nkteb',
    'ktibli',
    'nekel',
    'nakel',
    '3andi',
    'budgeti',
    'chkon',
    'anehi',
    'hajz',
    '7ajz',
    'nreservi',
    'reserva',
    'simsar',
    'mokri',
    'kra',
    'كراء',
    'حجز',
  ];

  static const List<String> _frenchKeywords = <String>[
    'je',
    'cherche',
    'logement',
    'appartement',
    'chambre',
    'budget',
    'proche',
    'pres',
    'près',
    'universite',
    'université',
    'colocation',
    'colocataire',
    'compatible',
    'pourquoi',
    'comparer',
    'disponible',
    'proprietaire',
    'propriétaire',
    'annonce',
    'prix',
    'ville',
    'filtre',
    'moins de',
    'meilleur',
    'adaptee',
    'adaptée',
    'resultats',
    'résultats',
    'reservation',
    'reserver',
    'agence',
    'agent',
    'visite',
    'bail',
    'contrat',
  ];

  static AssistantLanguage detectAssistantLanguage(
    String input, {
    AssistantLanguage? previousLanguage,
  }) {
    final lower = _normalize(input);
    final hasArabicScript = RegExp(r'[\u0600-\u06FF]').hasMatch(input);
    var tn = _score(lower, _tunisianKeywords);
    var fr = _score(lower, _frenchKeywords);
    if (lower.contains('je veux') || lower.contains('je cherche')) {
      fr += 2;
    }
    if (lower.contains('nheb') || lower.contains('n7eb') || lower.contains('nlawej') || lower.contains('nlawj')) {
      tn += 1;
    }
    if (hasArabicScript) {
      tn += 2;
    }

    if (tn > 0 && fr > 0 && (tn - fr).abs() <= 2) {
      return AssistantLanguage.mixed;
    }
    if (tn >= fr + 2) {
      return AssistantLanguage.tunisian;
    }
    if (fr >= tn + 2) {
      return AssistantLanguage.french;
    }
    if (tn > 0 && fr > 0) {
      return AssistantLanguage.mixed;
    }
    if (previousLanguage != null && previousLanguage != AssistantLanguage.unknown) {
      return previousLanguage;
    }
    return AssistantLanguage.french;
  }

  static bool isShortFollowUp(String normalizedInput) {
    final words = normalizedInput.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length > 3) return false;
    const followups = <String>[
      '3lech',
      'pourquoi',
      'why',
      'anehi',
      '5ir',
      'chkon',
      'compare',
      'ok',
      'c bon',
      'n2aked',
      'نأكد',
    ];
    return followups.any((f) => normalizedInput.contains(f));
  }

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('à', 'a')
        .replaceAll('ç', 'c')
        .replaceAll("'", ' ')
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF\s]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static int _score(String text, List<String> keywords) {
    var score = 0;
    for (final keyword in keywords) {
      if (text.contains(_normalize(keyword))) {
        score++;
      }
    }
    return score;
  }
}
