//Ce code choisit automatiquement la bonne méthode pour sélectionner des images selon la plateforme (mobile ou web) sans changer le reste de l’application.
import 'picked_image_data.dart';
import 'image_picker_service_stub.dart'
    if (dart.library.io) 'image_picker_service_io.dart'//import pour mobile
    if (dart.library.html) 'image_picker_service_web.dart'//import pour web
    as impl;

Future<PickedImageData?> pickProfileImage() => impl.pickProfileImage();//Cette fonction permet à l’utilisateur de sélectionner une image de profil, et elle utilise l’implémentation spécifique à la plateforme grâce à l’import conditionnel. Elle retourne un objet PickedImageData contenant les données de l’image sélectionnée, ou null si aucune image n’est sélectionnée ou si une erreur se produit.
Future<PickedImageData?> pickProfileImageFromCamera() => impl.pickProfileImageFromCamera();

Future<List<PickedImageData>> pickMultipleImages() => impl.pickMultipleImages();//Cette fonction permet à l’utilisateur de sélectionner plusieurs images, et elle utilise l’implémentation spécifique à la plateforme grâce à l’import conditionnel. Elle retourne une liste d’objets PickedImageData pour les images sélectionnées, ou une liste vide si aucune image n’est sélectionnée ou si une erreur se produit.
