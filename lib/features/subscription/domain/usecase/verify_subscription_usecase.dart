import '../repository/subscription_repository.dart';

class VerifySubscriptionUseCase {
  final SubscriptionRepository repository;

  VerifySubscriptionUseCase(this.repository);

  Future<void> call({
    required String purchaseToken,
    required String productId,
  }) {
    return repository.verifySubscription(
      purchaseToken: purchaseToken,
      productId: productId,
    );
  }
}