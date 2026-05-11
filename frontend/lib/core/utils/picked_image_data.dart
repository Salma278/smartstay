//Ce code définit un modèle simple pour représenter une image sélectionnée avec son contenu (bytes), son nom et son type
import 'dart:typed_data';

class PickedImageData {
  const PickedImageData({
    required this.bytes,//Les données de l’image sous forme de bytes, qui peuvent être utilisées pour afficher l’image ou la télécharger
    required this.fileName,//Le nom du fichier de l’image, qui peut être utilisé pour l’affichage ou pour les métadonnées
    this.mimeType,//Le type MIME de l’image (par exemple, image/jpeg), qui peut être utilisé pour déterminer le format de l’image ou pour les métadonnées
  });

  final Uint8List bytes;
  final String fileName;
  final String? mimeType;
}
