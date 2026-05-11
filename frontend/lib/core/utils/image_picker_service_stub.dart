//une implémentation vide (mock) des fonctions de sélection d’images, utilisée comme placeholder ou pour tester sans accès réel à la galerie.
import 'picked_image_data.dart';

Future<PickedImageData?> pickProfileImage() async {
  return null;
}//Cette fonction simule la sélection d’une image de profil, mais retourne toujours null, indiquant qu’aucune image n’a été sélectionnée. Elle peut être utilisée pour tester des scénarios où l’utilisateur ne choisit pas d’image ou pour éviter les dépendances sur des fonctionnalités spécifiques à la plateforme lors du développement ou des tests.

Future<PickedImageData?> pickProfileImageFromCamera() async {
  return null;
}

Future<List<PickedImageData>> pickMultipleImages() async {
  return const [];
}//Cette fonction simule la sélection de plusieurs images, mais retourne toujours une liste vide, indiquant qu’aucune image n’a été sélectionnée. Elle peut être utilisée pour tester des scénarios où l’utilisateur ne choisit pas d’images ou pour éviter les dépendances sur des fonctionnalités spécifiques à la plateforme lors du développement ou des tests.
