import 'package:in_app_purchase/in_app_purchase.dart';

import '../../domain/repository/subscription_repository.dart';
import '../datasources/subscription_remote_datasource.dart';
import '../model/subscription_model.dart';

class SubscriptionRepositoryImpl implements SubscriptionRepository {
  final SubscriptionRemoteDatasource remoteDatasource;

  SubscriptionRepositoryImpl({
    required this.remoteDatasource,
  });

  @override
  Future<List<ProductDetails>> getSubscriptions() {
    return remoteDatasource.getSubscriptions();
  }

  @override
  Future<void> buySubscription(ProductDetails product) {
    return remoteDatasource.buySubscription(product);
  }

  @override
  Future<void> restorePurchases() {
    return remoteDatasource.restorePurchases();
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      remoteDatasource.purchaseStream;

  // ✅ NEW: Secure methods
  @override
  Future<void> verifySubscription({
    required String purchaseToken,
    required String productId,
  }) {
    return remoteDatasource.verifySubscription(
      purchaseToken: purchaseToken,
      productId: productId,
    );
  }

  @override
  Future<void> checkSubscriptionStatus() {
    return remoteDatasource.checkSubscriptionStatus();
  }

  @override
  Future<SubscriptionModel?> getUserSubscriptionStatus() {
    return remoteDatasource.getUserSubscriptionStatus();
  }
}