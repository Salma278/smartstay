import 'dart:typed_data';

import '../entities/account_profile.dart';
import '../repositories/account_repository.dart';

class UploadProfilePhotoUseCase {
  const UploadProfilePhotoUseCase(this._repository);

  final AccountRepository _repository;

  Future<AccountProfile> call({
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  }) {
    return _repository.uploadProfilePhoto(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );
  }
}
