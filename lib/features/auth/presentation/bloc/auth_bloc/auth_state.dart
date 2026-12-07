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

/// A plain "it worked" message (e.g. profile updated).
/// It never means "navigate somewhere" – navigation uses the dedicated
/// states below (C3, C6).
final class AuthBlocSuccess extends AuthState {
  final String message;

  const AuthBlocSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

final class AuthPasswordResetSent extends AuthState {
  final String message;

  const AuthPasswordResetSent({required this.message});

  @override
  List<Object?> get props => [message];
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