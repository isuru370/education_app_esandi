// lib/core/di/auth_injection.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/di/injection_container.dart';
import '../data/datasource/auth_remote_datasource.dart';
import '../data/repository/auth_repository_impl.dart';
import '../domain/repository/auth_repository.dart';
import '../domain/usecase/check_auth_status_usecase.dart';
import '../domain/usecase/forgot_password_usecase.dart';
import '../domain/usecase/get_current_user_usecase.dart'; // ✅ ADD THIS
import '../domain/usecase/google_sign_in_usecase.dart';
import '../domain/usecase/login_usecase.dart';
import '../domain/usecase/logout_usecase.dart';
import '../domain/usecase/register_usecase.dart';
import '../domain/usecase/resend_verification_usecase.dart';
import '../domain/usecase/update_profile_usecase.dart';
import '../domain/usecase/verify_email_usecase.dart';
import '../presentation/bloc/auth_bloc/auth_bloc.dart';

Future<void> authInjection() async {
  /// Firebase
  sl.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);

  sl.registerLazySingleton<FirebaseFirestore>(() => FirebaseFirestore.instance);

  /// Google Sign In
  sl.registerLazySingleton<GoogleSignIn>(
    () => GoogleSignIn(scopes: ['email', 'profile']),
  );

  /// Data Source
  sl.registerLazySingleton<AuthRemoteDatasource>(
    () => AuthRemoteDatasourceImpl(
      firebaseAuth: sl<FirebaseAuth>(),
      firestore: sl<FirebaseFirestore>(),
      googleSignIn: sl<GoogleSignIn>(),
    ),
  );

  /// Repository
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(remoteDatasource: sl<AuthRemoteDatasource>()),
  );

  /// ============================================================
  /// UseCases
  /// ============================================================

  sl.registerLazySingleton(() => RegisterUserUseCase(sl<AuthRepository>()));

  sl.registerLazySingleton(() => LoginUserUseCase(sl<AuthRepository>()));

  sl.registerLazySingleton(() => ForgotPasswordUsecase(sl<AuthRepository>()));

  sl.registerLazySingleton(() => LogoutUserUseCase(sl<AuthRepository>()));

  sl.registerLazySingleton(() => VerifyEmailUsecase(sl<AuthRepository>()));

  sl.registerLazySingleton(
    () => ResendVerificationUsecase(sl<AuthRepository>()),
  );

  sl.registerLazySingleton(() => GoogleSignInUsecase(sl<AuthRepository>()));

  sl.registerLazySingleton(() => CheckAuthStatusUsecase(sl<AuthRepository>()));

  sl.registerLazySingleton(() => UpdateProfileUseCase(sl<AuthRepository>()));

  // ✅ ADD THIS: GetCurrentUserUsecase
  sl.registerLazySingleton(() => GetCurrentUserUsecase(sl<AuthRepository>()));

  /// ============================================================
  /// Bloc
  /// ============================================================

  sl.registerFactory<AuthBloc>(
    () => AuthBloc(
      registerUsecase: sl<RegisterUserUseCase>(),
      loginUsecase: sl<LoginUserUseCase>(),
      forgotPasswordUsecase: sl<ForgotPasswordUsecase>(),
      logoutUsecase: sl<LogoutUserUseCase>(),
      verifyEmailUsecase: sl<VerifyEmailUsecase>(),
      resendVerificationUsecase: sl<ResendVerificationUsecase>(),
      googleSignInUsecase: sl<GoogleSignInUsecase>(),
      checkAuthStatusUsecase: sl<CheckAuthStatusUsecase>(),
      updateProfileUsecase: sl<UpdateProfileUseCase>(),
      getCurrentUserUsecase: sl<GetCurrentUserUsecase>(), // ✅ ADD THIS
    ),
  );
}
