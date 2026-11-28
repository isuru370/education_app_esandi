import 'package:in_app_purchase/in_app_purchase.dart';

import '../../data/model/subscription_model.dart';

abstract class SubscriptionRepository {
  Future<List<ProductDetails>> getSubscriptions();

  Future<void> buySubscription(ProductDetails product);

  Future<void> restorePurchases();

  Stream<List<PurchaseDetails>> get purchaseStream;

  // ✅ NEW: Secure methods
  Future<void> verifySubscription({
    required String purchaseToken,
    required String productId,
  });

  Future<void> checkSubscriptionStatus();

  Future<SubscriptionModel?> getUserSubscriptionStatus();
}
