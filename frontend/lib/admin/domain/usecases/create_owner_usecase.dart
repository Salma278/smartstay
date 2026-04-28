import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class CreateOwnerUseCase {
  const CreateOwnerUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
    String? agencyName,
    String? address,
    String? ownerZone,
  }) {
    return _repository.createOwner(
      nom: nom,
      prenom: prenom,
      email: email,
      password: password,
      phone: phone,
      agencyName: agencyName,
      address: address,
      ownerZone: ownerZone,
    );
  }
}
