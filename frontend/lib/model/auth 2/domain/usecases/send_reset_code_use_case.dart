import '../repositories/auth_repository.dart';

class SendResetCodeUseCase {
  const SendResetCodeUseCase(this._repository);

  final AuthRepository _repository;

  Future<bool> call(String email) {
    return _repository.sendResetCode(email);
  }
}
