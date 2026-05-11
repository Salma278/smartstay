/*
 * TUN (Assistant Frontend):
 * - Dictionnaire synonymes pour mieux interpréter les filtres.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

enum FilterType { equipement, regle }

class FilterSynonymDefinition {
  const FilterSynonymDefinition({
    required this.canonicalName,
    required this.type,
    required this.synonyms,
  });

  final String canonicalName;
  final FilterType type;
  final List<String> synonyms;
}

const List<FilterSynonymDefinition> defaultFilterSynonymsConfig = [
  FilterSynonymDefinition(
    canonicalName: 'WIFI',
    type: FilterType.equipement,
    synonyms: ['wifi', 'wi-fi', 'wi fi', 'internet', 'connexion', 'انترنت'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Parking',
    type: FilterType.equipement,
    synonyms: ['parking', 'garage', 'place voiture', 'باركينغ'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Climatisation',
    type: FilterType.equipement,
    synonyms: ['climatisation', 'clim', 'climatiseur', 'مكيف', 'كليم'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Chauffage',
    type: FilterType.equipement,
    synonyms: ['chauffage', 'chauffe', 'heater', 'دفاية', 'sakhana', 'سخانة'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Meuble',
    type: FilterType.equipement,
    synonyms: ['meuble', 'meublee', 'meublé', 'mobili', 'مفروش'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Ascenseur',
    type: FilterType.equipement,
    synonyms: ['ascenseur', 'elevator', 'lift', 'مصعد'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Balcon',
    type: FilterType.equipement,
    synonyms: ['balcon', 'terrasse', 'شرفة'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Cuisine equipee',
    type: FilterType.equipement,
    synonyms: ['cuisine equipee', 'cuisine', 'kitchen', 'مطبخ'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Machine a laver',
    type: FilterType.equipement,
    synonyms: [
      'machine a laver',
      'machine laver',
      'lave linge',
      'lave-linge',
      'washing machine',
      'غسالة'
    ],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Securite',
    type: FilterType.equipement,
    synonyms: ['securite', 'securise', 'camera', 'gardien', 'امن'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Non fumeur',
    type: FilterType.regle,
    synonyms: ['non fumeur', 'sans fumeur', 'no smoking', 'ممنوع التدخين'],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Pas d\'animaux',
    type: FilterType.regle,
    synonyms: [
      'pas d animaux',
      'pas d\'animaux',
      'sans animaux',
      'no pets',
      'بدون حيوانات'
    ],
  ),
  FilterSynonymDefinition(
    canonicalName: 'Heures calmes',
    type: FilterType.regle,
    synonyms: ['heures calmes', 'calme', 'quiet hours', 'هدوء'],
  ),
];
