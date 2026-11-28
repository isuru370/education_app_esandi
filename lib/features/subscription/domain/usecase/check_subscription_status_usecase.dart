import '../repository/subscription_repository.dart';

class CheckSubscriptionStatusUseCase {
  final SubscriptionRepository repository;

  CheckSubscriptionStatusUseCase(this.repository);

  Future<void> call() {
    return repository.checkSubscriptionStatus();
  }
}