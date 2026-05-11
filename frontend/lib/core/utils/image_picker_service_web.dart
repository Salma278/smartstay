// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'picked_image_data.dart';

Future<PickedImageData?> pickProfileImage() async {
  final input = html.FileUploadInputElement()..accept = 'image/*';
  input.click();

  await input.onChange.first;
  final file = input.files?.first;
  if (file == null) return null;

  final reader = html.FileReader();
  final completer = Completer<PickedImageData?>();

  reader.onLoad.first.then((_) {
    final result = reader.result;
    Uint8List? bytes;

    if (result is ByteBuffer) {
      bytes = Uint8List.view(result);
    } else if (result is Uint8List) {
      bytes = result;
    } else if (result is List<int>) {
      bytes = Uint8List.fromList(result);
    }

    if (bytes == null || bytes.isEmpty) {
      completer.complete(null);
      return;
    }

    completer.complete(
      PickedImageData(bytes: bytes, fileName: file.name, mimeType: file.type),
    );
  });

  reader.onError.first.then((_) {
    if (!completer.isCompleted) {
      completer.complete(null);
    }
  });

  reader.readAsArrayBuffer(file);
  return completer.future;
}

Future<PickedImageData?> pickProfileImageFromCamera() async {
  // Web fallback: browsers may expose camera via the same picker flow.
  return pickProfileImage();
}

Future<List<PickedImageData>> pickMultipleImages() async {
  final input = html.FileUploadInputElement()
    ..accept = 'image/*'
    ..multiple = true;
  input.click();

  await input.onChange.first;
  final files = input.files;
  if (files == null || files.isEmpty) return const [];

  final pickedImages = <PickedImageData>[];
  for (final file in files) {
    final reader = html.FileReader();
    final completer = Completer<PickedImageData?>();

    reader.onLoad.first.then((_) {
      final result = reader.result;
      Uint8List? bytes;

      if (result is ByteBuffer) {
        bytes = Uint8List.view(result);
      } else if (result is Uint8List) {
        bytes = result;
      } else if (result is List<int>) {
        bytes = Uint8List.fromList(result);
      }

      if (bytes == null || bytes.isEmpty) {
        completer.complete(null);
        return;
      }

      completer.complete(
        PickedImageData(bytes: bytes, fileName: file.name, mimeType: file.type),
      );
    });

    reader.onError.first.then((_) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    });

    reader.readAsArrayBuffer(file);
    final picked = await completer.future;
    if (picked != null) {
      pickedImages.add(picked);
    }
  }

  return pickedImages;
}
