part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

final class RegisterSubmitted extends AuthEvent {
  final String fullName;
  final String email;
  final String password;
  final String? phoneNumber;
  final DateTime? birthday;

  const RegisterSubmitted({
    required this.fullName,
    required this.email,
    required this.password,
    this.phoneNumber,
    this.birthday,
  });

  @override
  List<Object?> get props => [fullName, email, password, phoneNumber, birthday];
}

final class LoginSubmitted extends AuthEvent {
  final String email;
  final String password;

  const LoginSubmitted({
    required this.email,
    required this.password,
  });

  @override
  List<Object?> get props => [email, password];
}

final class ForgotPasswordSubmitted extends AuthEvent {
  final String email;

  const ForgotPasswordSubmitted({required this.email});

  @override
  List<Object?> get props => [email];
}

final class VerifyEmailSubmitted extends AuthEvent {
  const VerifyEmailSubmitted();
}

final class GoogleSignInSubmitted extends AuthEvent {
  const GoogleSignInSubmitted();
}

final class CheckAuthStatus extends AuthEvent {
  const CheckAuthStatus();
}

final class LogoutSubmitted extends AuthEvent {
  const LogoutSubmitted();
}

final class ResendVerificationEmail extends AuthEvent {
  const ResendVerificationEmail();
}

final class UpdateProfileSubmitted extends AuthEvent {
  final String? fullName;
  final String? phoneNumber;
  final DateTime? birthday;

  const UpdateProfileSubmitted({
    this.fullName,
    this.phoneNumber,
    this.birthday,
  });

  @override
  List<Object?> get props => [fullName, phoneNumber, birthday];
}