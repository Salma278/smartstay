

import 'package:smartstay/views/home/property.dart';

class LocalPropertyRepository {
  List<Property> getProperties() {
    return [
      Property(
        id: 'p1',
        logementId: 1,
        nom: 'Studio cosy Manar',
        type: 'Studio',
        lieu: 'Tunis',
        prix: 480,
        note: 4.8,
        imageUrl:
            'https://images.unsplash.com/photo-1502672260266-1c1ef2d93688?auto=format&fit=crop&w=1200&q=80',
        description:
            'Studio moderne avec cuisine equipee, bureau de travail et balcon lumineux proche des commerces.',
        distance: '12 min du campus',
        facilities: const ['WiFi', 'Clim', 'Cuisine', 'Balcon'],
        favorite: true,
        rules: const ['Non fumeur', 'Pas danimaux'],
      ),
      Property(
        id: 'p2',
        logementId: 2,
        nom: 'Colocation confort Ariana',
        type: 'Colocation',
        lieu: 'Ariana',
        prix: 320,
        note: 4.5,
        imageUrl:
            'https://images.unsplash.com/photo-1494526585095-c41746248156?auto=format&fit=crop&w=1200&q=80',
        description:
            'Chambre en colocation dans un appartement spacieux avec salon partage et ambiance etudiante.',
        distance: '8 min du campus',
        facilities: const ['WiFi', 'Machine a laver', 'Cuisine', 'Parking'],
        rules: const ['Respect du calme', 'Visiteurs limites'],
      ),
      Property(
        id: 'p3',
        logementId: 3,
        nom: 'Chambre etudiante Sfax',
        type: 'Chambre',
        lieu: 'Sfax',
        prix: 260,
        note: 4.1,
        imageUrl:
            'https://images.unsplash.com/photo-1484154218962-a197022b5858?auto=format&fit=crop&w=1200&q=80',
        description:
            'Chambre meublee dans residence securisee avec acces rapide au transport et aux universites.',
        distance: '15 min du campus',
        facilities: const ['WiFi', 'Securite', 'Bureau'],
        rules: const ['Etudiants seulement'],
      ),
      Property(
        id: 'p4',
        logementId: 4,
        nom: 'Appartement centre ville',
        type: 'Apartment',
        lieu: 'Sousse',
        prix: 690,
        note: 4.9,
        imageUrl:
            'https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?auto=format&fit=crop&w=1200&q=80',
        description:
            'Appartement haut standing avec grande terrasse, deux chambres et vue degagee.',
        distance: '20 min du campus',
        facilities: const ['WiFi', 'Clim', 'Terrasse', 'Ascenseur'],
        favorite: true,
        rules: const ['Caution demandee'],
      ),
      Property(
        id: 'p5',
        logementId: 5,
        nom: 'Studio minimal La Marsa',
        type: 'Studio',
        lieu: 'La Marsa',
        prix: 540,
        note: 4.4,
        imageUrl:
            'https://images.unsplash.com/photo-1505693416388-ac5ce068fe85?auto=format&fit=crop&w=1200&q=80',
        description:
            'Studio calme avec coin nuit, cuisine ouverte et acces rapide aux commodites.',
        distance: '18 min du campus',
        facilities: const ['WiFi', 'Cuisine', 'Chauffage'],
      ),
    ];
  }
}
