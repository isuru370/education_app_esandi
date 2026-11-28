import 'package:in_app_purchase/in_app_purchase.dart';

import '../repository/subscription_repository.dart';

class GetSubscriptionsUseCase {
  final SubscriptionRepository repository;

  GetSubscriptionsUseCase(this.repository);

  Future<List<ProductDetails>> call() {
    return repository.getSubscriptions();
  }
}