import '../repository/auth_repository.dart';

class LoginUserUseCase {
  final AuthRepository repository;

  LoginUserUseCase(this.repository);

  Future<void> call(String email, String password) {
    return repository.loginUser(email, password);
  }
}