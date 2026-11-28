import '../repository/auth_repository.dart';

class ResendVerificationUsecase {
  final AuthRepository repository;

  ResendVerificationUsecase(this.repository);

  Future<void> call() async {
    await repository.resendVerification();
  }
}