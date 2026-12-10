import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/error/error_messages.dart';
import '../model/auth_user_model.dart';
import '../model/register_user_model.dart';

abstract class AuthRemoteDatasource {
  Future<void> registerUser(RegisterUserModel user);
  Future<void> loginUser(String email, String password);
  Future<void> sendPasswordResetEmail(String email);
  Future<void> sendEmailVerification();
  Future<bool> isEmailVerified();
  Future<User?> getCurrentUser();
  Future<void> signInWithGoogle();
  Future<void> signOut();
  Future<void> updateUserProfile(AuthUserModel user);
  Future<AuthUserModel?> getUserProfile(String uid);
  Future<void> refreshUser();
  
  // ✅ NEW: Get user with premium status from Firestore
  Future<AuthUserModel?> getUserWithPremiumStatus(String uid);
}

class AuthRemoteDatasourceImpl implements AuthRemoteDatasource {
  final FirebaseAuth firebaseAuth;
  final FirebaseFirestore firestore;
  final GoogleSignIn googleSignIn;

  AuthRemoteDatasourceImpl({
    required this.firebaseAuth,
    required this.firestore,
    required this.googleSignIn,
  });

  @override
  Future<void> registerUser(RegisterUserModel user) async {
    debugPrint('📝 [registerUser] Starting registration for: ${user.email}');

    try {
      final credential = await firebaseAuth.createUserWithEmailAndPassword(
        email: user.email,
        password: user.password,
      );

      final firebaseUser = credential.user;

      if (firebaseUser == null) {
        debugPrint('❌ [registerUser] User creation failed - user is null');
        throw AppException("User creation failed");
      }

      debugPrint('✅ [registerUser] User created with UID: ${firebaseUser.uid}');

      await firebaseUser.updateDisplayName(user.fullName);
      debugPrint('✅ [registerUser] Display name updated: ${user.fullName}');

      if (!firebaseUser.emailVerified) {
        await firebaseUser.sendEmailVerification();
        debugPrint('📧 [registerUser] Verification email sent to: ${user.email}');
      }

      final now = DateTime.now();

      // ✅ Save user to Firestore with isPremium = false (default)
      await firestore.collection("users").doc(firebaseUser.uid).set({
        "uid": firebaseUser.uid,
        "fullName": user.fullName,
        "email": user.email,
        "phoneNumber": user.phoneNumber,
        "birthday": user.birthday?.toIso8601String(),
        "userType": "user",
        "isPremium": false,  // ✅ Default to false
        "isEmailVerified": false,
        "isActive": true,
        "createdAt": now.toIso8601String(),
        "updatedAt": now.toIso8601String(),
      });

      debugPrint('✅ [registerUser] User data saved to Firestore');

      await firebaseUser.reload();
      debugPrint('✅ [registerUser] Registration completed successfully');
    } on FirebaseAuthException catch (e) {
      debugPrint('❌ [registerUser] FirebaseAuthException: ${e.code} - ${e.message}');
      switch (e.code) {
        case "email-already-in-use":
          throw AppException("Email already exists");
        case "weak-password":
          throw AppException("Password is too weak. Use at least 8 characters with letters and numbers.");
        case "invalid-email":
          throw AppException("Invalid email address");
        default:
          throw AppException(friendlyErrorMessage(e, fallback: "Registration failed. Please try again."));
      }
    } catch (e) {
      debugPrint('❌ [registerUser] Unexpected error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  @override
  Future<void> loginUser(String email, String password) async {
    debugPrint('🔑 [loginUser] Starting login for: $email');

    try {
      await firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      debugPrint('✅ [loginUser] Login successful for: $email');
    } on FirebaseAuthException catch (e) {
      debugPrint('❌ [loginUser] FirebaseAuthException: ${e.code} - ${e.message}');
      switch (e.code) {
        case "user-not-found":
          throw AppException("No account found with this email");
        case "wrong-password":
        case "invalid-credential":
          throw AppException("Incorrect email or password.");
        case "invalid-email":
          throw AppException("Invalid email address");
        default:
          throw AppException(friendlyErrorMessage(e, fallback: "Login failed. Please try again."));
      }
    } catch (e) {
      debugPrint('❌ [loginUser] Unexpected error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    debugPrint('📧 [sendPasswordResetEmail] Sending reset email to: $email');

    try {
      await firebaseAuth.sendPasswordResetEmail(email: email);
      debugPrint('✅ [sendPasswordResetEmail] Reset email sent successfully');
    } on FirebaseAuthException catch (e) {
      debugPrint('❌ [sendPasswordResetEmail] FirebaseAuthException: ${e.code} - ${e.message}');
      if (e.code == "user-not-found") {
        throw AppException("No account found with this email");
      }
      throw AppException(friendlyErrorMessage(e, fallback: "Could not send the reset email. Please try again."));
    } catch (e) {
      debugPrint('❌ [sendPasswordResetEmail] Unexpected error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    debugPrint('📧 [sendEmailVerification] Sending email verification');

    final user = firebaseAuth.currentUser;
    if (user == null) {
      debugPrint('❌ [sendEmailVerification] No user logged in');
      throw AppException("No user logged in");
    }

    if (!user.emailVerified) {
      await user.sendEmailVerification();
      debugPrint('✅ [sendEmailVerification] Verification email sent to: ${user.email}');
    } else {
      debugPrint('✅ [sendEmailVerification] Email already verified');
    }
  }

  @override
  Future<bool> isEmailVerified() async {
    final cachedUser = firebaseAuth.currentUser;
    if (cachedUser == null) {
      debugPrint('📧 [isEmailVerified] No user logged in');
      return false;
    }
    User user = cachedUser;

    // The cached user never changes after the link is clicked in the email,
    // so reload it from Firebase first (C5).
    try {
      await user.reload();
      user = firebaseAuth.currentUser ?? user;
    } catch (e) {
      debugPrint('⚠️ [isEmailVerified] reload failed: $e');
    }

    final isVerified = user.emailVerified;
    if (isVerified) {
      // Keep the Firestore copy in sync (ignore failures).
      firestore
          .collection("users")
          .doc(user.uid)
          .set({"isEmailVerified": true}, SetOptions(merge: true))
          .catchError((_) {});
    }
    debugPrint('📧 [isEmailVerified] Email verified: $isVerified for: ${user.email}');
    return isVerified;
  }

  @override
  Future<User?> getCurrentUser() async {
    final user = firebaseAuth.currentUser;
    debugPrint('👤 [getCurrentUser] Current user: ${user?.email ?? "No user"}');
    return user;
  }

  @override
  Future<void> signInWithGoogle() async {
    debugPrint('🌐 [signInWithGoogle] Starting Google Sign In');

    try {
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        debugPrint('❌ [signInWithGoogle] Sign-in canceled by user');
        throw AppException("Google Sign-In was canceled");
      }

      debugPrint('✅ [signInWithGoogle] Google user: ${googleUser.email}');

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
        accessToken: googleAuth.accessToken,
      );

      final UserCredential userCredential = await firebaseAuth.signInWithCredential(credential);

      final user = userCredential.user;

      if (user == null) {
        debugPrint('❌ [signInWithGoogle] Firebase user is null');
        throw AppException("Google Sign-In failed.");
      }

      debugPrint('✅ [signInWithGoogle] Firebase user: ${user.uid} - ${user.email}');

      // ✅ Save new user to Firestore with isPremium = false
      if (userCredential.additionalUserInfo?.isNewUser ?? false) {
        debugPrint('📝 [signInWithGoogle] New user detected, saving to Firestore');

        final now = DateTime.now();

        await firestore.collection("users").doc(user.uid).set({
          "uid": user.uid,
          "fullName": user.displayName ?? 'User',
          "email": user.email ?? '',
          "phoneNumber": user.phoneNumber,
          "birthday": null,
          "userType": "user",
          "isPremium": false,  // ✅ Default to false
          "isEmailVerified": user.emailVerified,
          "isActive": true,
          "createdAt": now.toIso8601String(),
          "updatedAt": now.toIso8601String(),
        });
        debugPrint('✅ [signInWithGoogle] New user saved to Firestore');
      } else {
        debugPrint('✅ [signInWithGoogle] Existing user logged in');
      }

      debugPrint('✅ [signInWithGoogle] Google Sign-In completed successfully');
    } on FirebaseAuthException catch (e) {
      debugPrint('❌ [signInWithGoogle] FirebaseAuthException: ${e.code} - ${e.message}');

      if (e.code == 'account-exists-with-different-credential') {
        throw AppException("An account already exists with the same email but different sign-in method.");
      } else {
        throw AppException(friendlyErrorMessage(e, fallback: "Google Sign-In failed. Please try again."));
      }
    } catch (e) {
      debugPrint('❌ [signInWithGoogle] Unexpected error: $e');
      if (e is AppException && !e.message.contains('canceled')) rethrow;

      if (e.toString().contains('canceled')) {
        throw AppException("Google Sign-In was canceled. Please try again.");
      } else if (e.toString().contains('network')) {
        throw AppException("No internet connection. Please check your network.");
      } else if (e.toString().contains('channel-error')) {
        throw AppException("Google Sign-In initialization failed. Please restart the app.");
      } else {
        throw AppException("An unexpected error occurred. Please try again.");
      }
    }
  }

  @override
  Future<void> signOut() async {
    debugPrint('🚪 [signOut] Starting sign out');

    try {
      await firebaseAuth.signOut();
      debugPrint('✅ [signOut] Firebase sign out successful');

      try {
        await googleSignIn.signOut();
        debugPrint('✅ [signOut] Google sign out successful');
      } catch (e) {
        debugPrint('⚠️ [signOut] Google sign out error (ignored): $e');
      }
    } catch (e) {
      debugPrint('❌ [signOut] Unexpected error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  @override
  Future<void> updateUserProfile(AuthUserModel user) async {
    debugPrint('✏️ [updateUserProfile] Updating profile for user');

    final currentUser = firebaseAuth.currentUser;

    if (currentUser == null) {
      debugPrint('❌ [updateUserProfile] No logged in user');
      throw AppException("No logged in user");
    }

    try {
      if (user.fullName != null && user.fullName!.isNotEmpty) {
        await currentUser.updateDisplayName(user.fullName);
        debugPrint('✅ [updateUserProfile] Display name updated to: ${user.fullName}');
      }

      final Map<String, dynamic> updateData = {
        "updatedAt": DateTime.now().toIso8601String(),
      };

      if (user.fullName != null && user.fullName!.isNotEmpty) {
        updateData["fullName"] = user.fullName;
      }
      if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty) {
        updateData["phoneNumber"] = user.phoneNumber;
      }
      if (user.birthday != null) {
        updateData["birthday"] = user.birthday!.toIso8601String();
      }

      await firestore
          .collection("users")
          .doc(currentUser.uid)
          .set(updateData, SetOptions(merge: true));
      debugPrint('✅ [updateUserProfile] Firestore updated for UID: ${currentUser.uid}');

      await currentUser.reload();
      debugPrint('✅ [updateUserProfile] Profile update completed');
    } catch (e) {
      debugPrint('❌ [updateUserProfile] Error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  @override
  Future<AuthUserModel?> getUserProfile(String uid) async {
    debugPrint('👤 [getUserProfile] Fetching profile for UID: $uid');

    try {
      final doc = await firestore.collection("users").doc(uid).get();

      if (!doc.exists) {
        debugPrint('⚠️ [getUserProfile] User document not found for UID: $uid');
        return null;
      }

      final data = doc.data()!;
      debugPrint('✅ [getUserProfile] Profile found for UID: $uid');

      return AuthUserModel(
        uid: data["uid"] as String?,
        fullName: data["fullName"] as String?,
        email: data["email"] as String,
        phoneNumber: data["phoneNumber"] as String?,
        birthday: data["birthday"] != null
            ? DateTime.parse(data["birthday"] as String)
            : null,
        userType: data["userType"] as String? ?? "user",
        isPremium: data["isPremium"] as bool? ?? false,
        isEmailVerified: data["isEmailVerified"] as bool? ?? false,
        isActive: data["isActive"] as bool? ?? true,
        aiEnabled: data["aiEnabled"] as bool? ?? true,
        createdAt: data["createdAt"] != null
            ? DateTime.parse(data["createdAt"] as String)
            : null,
        updatedAt: data["updatedAt"] != null
            ? DateTime.parse(data["updatedAt"] as String)
            : null,
      );
    } catch (e) {
      debugPrint('❌ [getUserProfile] Error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  // ✅ NEW: Get user with premium status from Firestore
  @override
  Future<AuthUserModel?> getUserWithPremiumStatus(String uid) async {
    debugPrint('👤 [getUserWithPremiumStatus] Fetching user with premium for UID: $uid');

    try {
      final doc = await firestore.collection("users").doc(uid).get();

      if (!doc.exists) {
        debugPrint('⚠️ [getUserWithPremiumStatus] User document not found');
        return null;
      }

      final data = doc.data()!;
      
      // ✅ Also check subscriptions collection for active subscription
      final subscriptionDoc = await firestore
          .collection("subscriptions")
          .where("uid", isEqualTo: uid)
          .where("state", isEqualTo: "active")
          .limit(1)
          .get();

      bool isPremium = data["isPremium"] as bool? ?? false;
      
      // If subscription exists and is active, ensure isPremium is true
      if (subscriptionDoc.docs.isNotEmpty) {
        isPremium = true;
      }

      debugPrint('✅ [getUserWithPremiumStatus] Premium status: $isPremium');

      return AuthUserModel(
        uid: data["uid"] as String?,
        fullName: data["fullName"] as String?,
        email: data["email"] as String,
        phoneNumber: data["phoneNumber"] as String?,
        birthday: data["birthday"] != null
            ? DateTime.parse(data["birthday"] as String)
            : null,
        userType: data["userType"] as String? ?? "user",
        isPremium: isPremium,
        isEmailVerified: data["isEmailVerified"] as bool? ?? false,
        isActive: data["isActive"] as bool? ?? true,
        aiEnabled: data["aiEnabled"] as bool? ?? true,
        createdAt: data["createdAt"] != null
            ? DateTime.parse(data["createdAt"] as String)
            : null,
        updatedAt: data["updatedAt"] != null
            ? DateTime.parse(data["updatedAt"] as String)
            : null,
      );
    } catch (e) {
      debugPrint('❌ [getUserWithPremiumStatus] Error: $e');
      if (e is AppException) rethrow;
      throw AppException(friendlyErrorMessage(e));
    }
  }

  @override
  Future<void> refreshUser() async {
    debugPrint('🔄 [refreshUser] Refreshing user data');

    final user = firebaseAuth.currentUser;
    if (user != null) {
      try {
        await user.reload();
        debugPrint('✅ [refreshUser] User refreshed successfully');
      } catch (e) {
        debugPrint('❌ [refreshUser] Error refreshing user: $e');
        rethrow;
      }
    } else {
      debugPrint('⚠️ [refreshUser] No user to refresh');
    }
  }
}