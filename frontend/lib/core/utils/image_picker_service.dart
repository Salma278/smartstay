import 'picked_image_data.dart';
import 'image_picker_service_stub.dart'
    if (dart.library.io) 'image_picker_service_io.dart'
    if (dart.library.html) 'image_picker_service_web.dart'
    as impl;

Future<PickedImageData?> pickProfileImage() => impl.pickProfileImage();

Future<List<PickedImageData>> pickMultipleImages() => impl.pickMultipleImages();
