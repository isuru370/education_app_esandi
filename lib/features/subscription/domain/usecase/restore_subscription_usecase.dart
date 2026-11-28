import '../repository/subscription_repository.dart';

class RestoreSubscriptionUseCase {
  final SubscriptionRepository repository;

  RestoreSubscriptionUseCase(this.repository);

  Future<void> call() {
    return repository.restorePurchases();
  }
}
