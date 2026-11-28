import '../../data/model/auth_user_model.dart';
import '../repository/auth_repository.dart';

class GetCurrentUserUsecase {
  final AuthRepository repository;

  GetCurrentUserUsecase(this.repository);

  // ✅ Updated to include premium status
  Future<AuthUserModel?> call({bool withPremium = true}) async {
    if (withPremium) {
      return await repository.getCurrentUserWithPremiumStatus();
    }
    return await repository.getCurrentUserProfile();
  }
}