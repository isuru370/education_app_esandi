import '../../data/model/register_user_model.dart';
import '../repository/auth_repository.dart';

class RegisterUserUseCase {
  final AuthRepository repository;

  RegisterUserUseCase(this.repository);

  Future<void> call({
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
    DateTime? birthday,
  }) async {
    final user = RegisterUserModel(
      fullName: fullName,
      email: email,
      password: password,
      phoneNumber: phoneNumber,
      birthday: birthday,
    );
    await repository.registerUser(user);
  }
}