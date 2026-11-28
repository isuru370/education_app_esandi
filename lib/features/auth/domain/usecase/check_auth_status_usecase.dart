import '../repository/auth_repository.dart';

class CheckAuthStatusUsecase {
  final AuthRepository repository;

  CheckAuthStatusUsecase(this.repository);

  Future<bool> call() async {
    return await repository.isUserLoggedIn();
  }
}