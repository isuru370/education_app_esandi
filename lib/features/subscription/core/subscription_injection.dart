import '../../../core/di/injection_container.dart';
import '../data/datasources/subscription_remote_datasource.dart';
import '../data/repository/subscription_repository_impl.dart';
import '../domain/repository/subscription_repository.dart';
import '../domain/usecase/check_subscription_status_usecase.dart';
import '../domain/usecase/get_subscriptions_usecase.dart';
import '../domain/usecase/get_user_subscription_status_usecase.dart';
import '../domain/usecase/purchase_subscription_usecase.dart';
import '../domain/usecase/restore_subscription_usecase.dart';
import '../domain/usecase/verify_subscription_usecase.dart';
import '../presentation/bloc/subscription/subscription_bloc.dart';

Future<void> subscriptionInjection() async {
  /// ==========================
  /// Datasource
  /// ==========================
  sl.registerLazySingleton<SubscriptionRemoteDatasource>(
    () => SubscriptionRemoteDatasourceImpl(),
  );

  /// ==========================
  /// Repository
  /// ==========================
  sl.registerLazySingleton<SubscriptionRepository>(
    () => SubscriptionRepositoryImpl(
      remoteDatasource: sl<SubscriptionRemoteDatasource>(),
    ),
  );

  /// ==========================
  /// UseCases
  /// ==========================

  // Existing UseCases
  sl.registerLazySingleton(
    () => GetSubscriptionsUseCase(sl<SubscriptionRepository>()),
  );

  sl.registerLazySingleton(
    () => PurchaseSubscriptionUseCase(sl<SubscriptionRepository>()),
  );

  sl.registerLazySingleton(
    () => RestoreSubscriptionUseCase(sl<SubscriptionRepository>()),
  );

  // ✅ NEW: Secure UseCases
  sl.registerLazySingleton(
    () => VerifySubscriptionUseCase(sl<SubscriptionRepository>()),
  );

  sl.registerLazySingleton(
    () => CheckSubscriptionStatusUseCase(sl<SubscriptionRepository>()),
  );

  sl.registerLazySingleton(
    () => GetUserSubscriptionStatusUseCase(sl<SubscriptionRepository>()),
  );

  /// ==========================
  /// Bloc
  /// ==========================

  sl.registerFactory(
    () => SubscriptionBloc(
      getSubscriptionsUseCase: sl<GetSubscriptionsUseCase>(),
      purchaseSubscriptionUseCase: sl<PurchaseSubscriptionUseCase>(),
      restoreSubscriptionUseCase: sl<RestoreSubscriptionUseCase>(),
      verifySubscriptionUseCase: sl<VerifySubscriptionUseCase>(), // ✅ NEW
      checkSubscriptionStatusUseCase:
          sl<CheckSubscriptionStatusUseCase>(), // ✅ NEW
      getUserSubscriptionStatusUseCase:
          sl<GetUserSubscriptionStatusUseCase>(), // ✅ NEW
      purchaseStream: sl<SubscriptionRepository>().purchaseStream,
    ),
  );
}
