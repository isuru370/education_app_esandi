import '../repository/auth_repository.dart';

class VerifyEmailUsecase {
  final AuthRepository repository;

  VerifyEmailUsecase(this.repository);

  Future<bool> call() async {
    return await repository.checkEmailVerification();
  }
}