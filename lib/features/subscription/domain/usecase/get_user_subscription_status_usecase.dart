import '../../data/model/subscription_model.dart';
import '../repository/subscription_repository.dart';

class GetUserSubscriptionStatusUseCase {
  final SubscriptionRepository repository;

  GetUserSubscriptionStatusUseCase(this.repository);

  Future<SubscriptionModel?> call() {
    return repository.getUserSubscriptionStatus();
  }
}