import 'package:in_app_purchase/in_app_purchase.dart';

import '../repository/subscription_repository.dart';

class PurchaseSubscriptionUseCase {
  final SubscriptionRepository repository;

  PurchaseSubscriptionUseCase(this.repository);

  Future<void> call(ProductDetails product) {
    return repository.buySubscription(product);
  }
}