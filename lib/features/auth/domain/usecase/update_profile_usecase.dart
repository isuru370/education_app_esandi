import 'package:firebase_auth/firebase_auth.dart';

import '../../data/model/auth_user_model.dart';
import '../repository/auth_repository.dart';

class UpdateProfileUseCase {
  final AuthRepository repository;

  UpdateProfileUseCase(this.repository);

  Future<void> call({
    String? fullName,
    String? phoneNumber,
    DateTime? birthday,
  }) async {
    // Get current user email from Firebase
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception('No user logged in');
    }

    final user = AuthUserModel(
      uid: currentUser.uid,
      fullName: fullName,
      email: currentUser.email ?? '',
      phoneNumber: phoneNumber,
      birthday: birthday,
    );
    await repository.updateProfile(user);
  }
}