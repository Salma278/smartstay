import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetConversationsUseCase {
  const GetConversationsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({int page = 0, int pageSize = 25}) {
    return _repository.getConversations(page: page, pageSize: pageSize);
  }
}
