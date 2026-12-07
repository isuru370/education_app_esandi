import 'package:flutter/foundation.dart';

import '../../features/auth/data/model/auth_user_model.dart';

/// Holds the signed-in user's profile (role, premium) for the whole app.
///
/// [AuthBloc] keeps it up to date. Widgets and the router read it instead
/// of depending on the *current* AuthBloc state, which can change to
/// loading / failure / success at any time (root cause of C3).
class AuthSession extends ValueNotifier<AuthUserModel?> {
  AuthSession._() : super(null);

  static final AuthSession instance = AuthSession._();

  AuthUserModel? get user => value;

  bool get isLoggedIn => value != null;

  bool get isAdmin => (value?.userType ?? 'user') == 'admin';

  bool get isPremium => value?.isPremium ?? false;

  void setUser(AuthUserModel? user) => value = user;

  void clear() => value = null;
}
