import '../../data/model/auth_user_model.dart';
import '../../data/model/register_user_model.dart';

abstract class AuthRepository {
  // Register - uses RegisterUserModel
  Future<void> registerUser(RegisterUserModel user);
  
  // Login
  Future<void> loginUser(String email, String password);
  
  // Forgot Password
  Future<void> forgotPassword(String email);
  
  // Verify Email
  Future<void> verifyEmail();
  
  // Resend Verification
  Future<void> resendVerification();
  
  // Google Sign In
  Future<void> signInWithGoogle();
  
  // Sign Out
  Future<void> signOut();
  
  // Check Email Verification Status
  Future<bool> checkEmailVerification();
  
  // Check if User is Logged In
  Future<bool> isUserLoggedIn();
  
  // Update Profile - uses AuthUserModel
  Future<void> updateProfile(AuthUserModel user);
  
  // Get Current User Profile
  Future<AuthUserModel?> getCurrentUserProfile();
  
  // ✅ NEW: Get current user with premium status
  Future<AuthUserModel?> getCurrentUserWithPremiumStatus();
}