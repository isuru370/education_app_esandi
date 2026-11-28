import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/model/auth_user_model.dart';
import '../../../domain/usecase/check_auth_status_usecase.dart';
import '../../../domain/usecase/forgot_password_usecase.dart';
import '../../../domain/usecase/get_current_user_usecase.dart';
import '../../../domain/usecase/google_sign_in_usecase.dart';
import '../../../domain/usecase/login_usecase.dart';
import '../../../domain/usecase/logout_usecase.dart';
import '../../../domain/usecase/register_usecase.dart';
import '../../../domain/usecase/resend_verification_usecase.dart';
import '../../../domain/usecase/update_profile_usecase.dart';
import '../../../domain/usecase/verify_email_usecase.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final RegisterUserUseCase registerUsecase;
  final LoginUserUseCase loginUsecase;
  final ForgotPasswordUsecase forgotPasswordUsecase;
  final LogoutUserUseCase logoutUsecase;
  final VerifyEmailUsecase verifyEmailUsecase;
  final ResendVerificationUsecase resendVerificationUsecase;
  final GoogleSignInUsecase googleSignInUsecase;
  final CheckAuthStatusUsecase checkAuthStatusUsecase;
  final UpdateProfileUseCase updateProfileUsecase;
  final GetCurrentUserUsecase getCurrentUserUsecase; // ✅ Add this

  AuthBloc({
    required this.registerUsecase,
    required this.loginUsecase,
    required this.forgotPasswordUsecase,
    required this.logoutUsecase,
    required this.verifyEmailUsecase,
    required this.resendVerificationUsecase,
    required this.googleSignInUsecase,
    required this.checkAuthStatusUsecase,
    required this.updateProfileUsecase,
    required this.getCurrentUserUsecase, // ✅ Add this
  }) : super(const AuthBlocInitial()) {
    on<RegisterSubmitted>(_onRegisterSubmitted);
    on<LoginSubmitted>(_onLoginSubmitted);
    on<ForgotPasswordSubmitted>(_onForgotPasswordSubmitted);
    on<VerifyEmailSubmitted>(_onVerifyEmailSubmitted);
    on<GoogleSignInSubmitted>(_onGoogleSignInSubmitted);
    on<CheckAuthStatus>(_onCheckAuthStatus);
    on<LogoutSubmitted>(_onLogoutSubmitted);
    on<ResendVerificationEmail>(_onResendVerificationEmail);
    on<UpdateProfileSubmitted>(_onUpdateProfileSubmitted);
  }

  /// ============================================================
  /// 1. REGISTER
  /// ============================================================
  Future<void> _onRegisterSubmitted(
    RegisterSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await registerUsecase(
        fullName: event.fullName,
        email: event.email,
        password: event.password,
        phoneNumber: event.phoneNumber,
        birthday: event.birthday,
      );

      // ✅ Get user with premium status after registration
      final user = await getCurrentUserUsecase(withPremium: true);

      if (user != null) {
        emit(AuthEmailVerificationRequired(email: user.email, user: user));
      } else {
        emit(
          AuthEmailVerificationRequired(
            email: event.email,
            user: AuthUserModel(
              uid: '',
              fullName: event.fullName,
              email: event.email,
              phoneNumber: event.phoneNumber,
              birthday: event.birthday,
            ),
          ),
        );
      }

      emit(
        const AuthBlocSuccess(
          message: 'Registration successful! Please verify your email.',
        ),
      );
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 2. LOGIN
  /// ============================================================
  Future<void> _onLoginSubmitted(
    LoginSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await loginUsecase(event.email, event.password);

      // Check if email is verified
      final isVerified = await verifyEmailUsecase();

      // ✅ Get user with premium status
      final user = await getCurrentUserUsecase(withPremium: true);

      if (user == null) {
        emit(AuthBlocFailure('Failed to load user data'));
        return;
      }

      if (isVerified) {
        emit(AuthAuthenticated(user: user));
        emit(
          const AuthBlocSuccess(
            message: 'Login successful!',
            isEmailVerified: true,
          ),
        );
      } else {
        emit(AuthEmailVerificationRequired(email: user.email, user: user));
        emit(
          const AuthBlocSuccess(
            message: 'Please verify your email first.',
            isEmailVerified: false,
          ),
        );
      }
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 3. FORGOT PASSWORD
  /// ============================================================
  Future<void> _onForgotPasswordSubmitted(
    ForgotPasswordSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await forgotPasswordUsecase(event.email);

      emit(
        const AuthBlocSuccess(
          message: 'Password reset email sent! Please check your inbox.',
        ),
      );
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 4. VERIFY EMAIL (Check Verification Status)
  /// ============================================================
  Future<void> _onVerifyEmailSubmitted(
    VerifyEmailSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      final isVerified = await verifyEmailUsecase();

      if (isVerified) {
        // ✅ Get user with premium status
        final user = await getCurrentUserUsecase(withPremium: true);

        if (user != null) {
          emit(AuthAuthenticated(user: user));
        } else {
          emit(const AuthUnauthenticated());
        }

        emit(
          const AuthBlocSuccess(
            message: 'Email verified successfully!',
            isEmailVerified: true,
          ),
        );
      } else {
        emit(
          const AuthBlocFailure(
            'Email not verified yet. Please check your inbox.',
          ),
        );
      }
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 5. GOOGLE SIGN IN
  /// ============================================================
  Future<void> _onGoogleSignInSubmitted(
    GoogleSignInSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await googleSignInUsecase();

      final isVerified = await verifyEmailUsecase();

      // ✅ Get user with premium status
      final user = await getCurrentUserUsecase(withPremium: true);

      if (user == null) {
        emit(AuthBlocFailure('Failed to load user data'));
        return;
      }

      if (isVerified) {
        emit(AuthAuthenticated(user: user));
        emit(
          const AuthBlocSuccess(
            message: 'Google Sign In successful!',
            isEmailVerified: true,
          ),
        );
      } else {
        emit(AuthEmailVerificationRequired(email: user.email, user: user));
        emit(
          const AuthBlocSuccess(
            message: 'Please verify your email.',
            isEmailVerified: false,
          ),
        );
      }
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 6. CHECK AUTH STATUS
  /// ============================================================
  Future<void> _onCheckAuthStatus(
    CheckAuthStatus event,
    Emitter<AuthState> emit,
  ) async {
    // ✅ Don't emit loading here - splash handles it
    try {
      final isLoggedIn = await checkAuthStatusUsecase();

      if (isLoggedIn) {
        final isVerified = await verifyEmailUsecase();

        // ✅ Get user with premium status
        final user = await getCurrentUserUsecase(withPremium: true);

        if (user == null) {
          emit(const AuthUnauthenticated());
          return;
        }

        if (isVerified) {
          emit(AuthAuthenticated(user: user));
        } else {
          emit(AuthEmailVerificationRequired(email: user.email, user: user));
        }
      } else {
        emit(const AuthUnauthenticated());
      }
    } catch (_) {
      emit(const AuthUnauthenticated());
    }
  }

  /// ============================================================
  /// 7. LOGOUT
  /// ============================================================
  Future<void> _onLogoutSubmitted(
    LogoutSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await logoutUsecase();
      emit(const AuthUnauthenticated());
      emit(const AuthBlocSuccess(message: 'Logged out successfully'));
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 8. RESEND VERIFICATION EMAIL
  /// ============================================================
  Future<void> _onResendVerificationEmail(
    ResendVerificationEmail event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await resendVerificationUsecase();
      emit(
        const AuthEmailVerificationSent(
          message: 'Verification email resent. Please check your inbox.',
        ),
      );
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// 9. UPDATE PROFILE
  /// ============================================================
  Future<void> _onUpdateProfileSubmitted(
    UpdateProfileSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthBlocLoading());

    try {
      await updateProfileUsecase(
        fullName: event.fullName,
        phoneNumber: event.phoneNumber,
        birthday: event.birthday,
      );

      // ✅ Get updated user with premium status
      final user = await getCurrentUserUsecase(withPremium: true);

      if (user != null) {
        emit(AuthAuthenticated(user: user));
      }

      emit(const AuthBlocSuccess(message: 'Profile updated successfully!'));
    } on Exception catch (e) {
      emit(AuthBlocFailure(e.toString()));
    } catch (e) {
      emit(AuthBlocFailure(e.toString()));
    }
  }

  /// ============================================================
  /// HELPER: Get Current User (Optional)
  /// ============================================================
  User? get currentUser => FirebaseAuth.instance.currentUser;
}
