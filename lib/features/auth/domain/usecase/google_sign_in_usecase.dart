import '../repository/auth_repository.dart';

class GoogleSignInUsecase {
  final AuthRepository repository;

  GoogleSignInUsecase(this.repository);

  Future<void> call() async {
    await repository.signInWithGoogle();
  }
}