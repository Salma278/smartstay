import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class CreateStudentUseCase {
  const CreateStudentUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
  }) {
    return _repository.createStudent(
      nom: nom,
      prenom: prenom,
      email: email,
      password: password,
      phone: phone,
    );
  }
}
