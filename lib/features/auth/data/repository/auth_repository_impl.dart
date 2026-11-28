import '../../data/model/auth_user_model.dart';
import '../../data/model/register_user_model.dart';
import '../../domain/repository/auth_repository.dart';
import '../datasource/auth_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDatasource remoteDatasource;

  AuthRepositoryImpl({required this.remoteDatasource});

  @override
  Future<void> registerUser(RegisterUserModel user) {
    return remoteDatasource.registerUser(user);
  }

  @override
  Future<void> loginUser(String email, String password) {
    return remoteDatasource.loginUser(email, password);
  }

  @override
  Future<void> forgotPassword(String email) {
    return remoteDatasource.sendPasswordResetEmail(email);
  }

  @override
  Future<void> verifyEmail() {
    return remoteDatasource.sendEmailVerification();
  }

  @override
  Future<void> resendVerification() {
    return remoteDatasource.sendEmailVerification();
  }

  @override
  Future<void> signInWithGoogle() {
    return remoteDatasource.signInWithGoogle();
  }

  @override
  Future<void> signOut() {
    return remoteDatasource.signOut();
  }

  @override
  Future<bool> checkEmailVerification() {
    return remoteDatasource.isEmailVerified();
  }

  @override
  Future<bool> isUserLoggedIn() async {
    final user = await remoteDatasource.getCurrentUser();
    return user != null;
  }

  @override
  Future<void> updateProfile(AuthUserModel user) {
    return remoteDatasource.updateUserProfile(user);
  }

  @override
  Future<AuthUserModel?> getCurrentUserProfile() async {
    final user = await remoteDatasource.getCurrentUser();
    if (user == null) return null;
    return remoteDatasource.getUserProfile(user.uid);
  }

  // ✅ NEW: Get current user with premium status
  @override
  Future<AuthUserModel?> getCurrentUserWithPremiumStatus() async {
    final user = await remoteDatasource.getCurrentUser();
    if (user == null) return null;
    return remoteDatasource.getUserWithPremiumStatus(user.uid);
  }
}