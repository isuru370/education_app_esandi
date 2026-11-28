part of 'auth_bloc.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

final class AuthBlocInitial extends AuthState {
  const AuthBlocInitial();
}

final class AuthBlocLoading extends AuthState {
  const AuthBlocLoading();
}

final class AuthBlocSuccess extends AuthState {
  final String message;
  final bool isEmailVerified;

  const AuthBlocSuccess({
    required this.message,
    this.isEmailVerified = false,
  });

  @override
  List<Object?> get props => [message, isEmailVerified];
}

final class AuthBlocFailure extends AuthState {
  final String message;

  const AuthBlocFailure(this.message);

  @override
  List<Object?> get props => [message];
}

final class AuthEmailVerificationRequired extends AuthState {
  final String email;
  final AuthUserModel user; // ✅ Added user

  const AuthEmailVerificationRequired({
    required this.email,
    required this.user,
  });

  @override
  List<Object?> get props => [email, user];
}

final class AuthAuthenticated extends AuthState {
  final AuthUserModel user; // ✅ Changed to full user model

  const AuthAuthenticated({required this.user});

  @override
  List<Object?> get props => [user];
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

final class AuthEmailVerificationSent extends AuthState {
  final String message;

  const AuthEmailVerificationSent({required this.message});

  @override
  List<Object?> get props => [message];
}