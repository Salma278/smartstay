import 'package:image_picker/image_picker.dart';

import 'picked_image_data.dart';

final ImagePicker _picker = ImagePicker();

Future<PickedImageData?> pickProfileImage() async {
  final file = await _picker.pickImage(source: ImageSource.gallery);
  if (file == null) return null;

  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) return null;

  return PickedImageData(
    bytes: bytes,
    fileName: file.name,
    mimeType: file.mimeType,
  );
}

Future<PickedImageData?> pickProfileImageFromCamera() async {
  final file = await _picker.pickImage(source: ImageSource.camera);
  if (file == null) return null;

  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) return null;

  return PickedImageData(
    bytes: bytes,
    fileName: file.name,
    mimeType: file.mimeType,
  );
}

Future<List<PickedImageData>> pickMultipleImages() async {
  final files = await _picker.pickMultiImage();
  if (files.isEmpty) return const [];

  final picked = <PickedImageData>[];
  for (final file in files) {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) continue;
    picked.add(
      PickedImageData(
        bytes: bytes,
        fileName: file.name,
        mimeType: file.mimeType,
      ),
    );
  }
  return picked;
}
