import 'package:get_it/get_it.dart';

import '../../features/auth/core/auth_injection.dart' as authDI;
import '../../features/subscription/core/subscription_injection.dart';

final sl = GetIt.instance;

Future<void> init() async {
  await authDI.authInjection();
  await subscriptionInjection();
}
