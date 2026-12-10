import 'package:get_it/get_it.dart';

import '../../features/auth/core/auth_injection.dart' as auth_di;
import '../../features/subscription/core/subscription_injection.dart';

final sl = GetIt.instance;

Future<void> init() async {
  await auth_di.authInjection();
  await subscriptionInjection();
}
