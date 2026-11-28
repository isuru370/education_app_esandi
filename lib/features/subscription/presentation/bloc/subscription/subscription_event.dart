part of 'subscription_bloc.dart';

sealed class SubscriptionEvent extends Equatable {
  const SubscriptionEvent();

  @override
  List<Object?> get props => [];
}

/// Load subscriptions
class LoadSubscriptions extends SubscriptionEvent {}

/// Buy subscription
class BuySubscription extends SubscriptionEvent {
  final ProductDetails product;

  const BuySubscription(this.product);

  @override
  List<Object?> get props => [product];
}

/// Restore purchases
class RestorePurchases extends SubscriptionEvent {}

/// Purchase updates from Google Play
class PurchaseUpdated extends SubscriptionEvent {
  final List<PurchaseDetails> purchases;

  const PurchaseUpdated(this.purchases);

  @override
  List<Object?> get props => [purchases];
}

// ✅ NEW: Verify purchase via Firebase Function
class VerifyPurchase extends SubscriptionEvent {
  final String purchaseToken;
  final String productId;

  const VerifyPurchase({
    required this.purchaseToken,
    required this.productId,
  });

  @override
  List<Object?> get props => [purchaseToken, productId];
}

// ✅ NEW: Check subscription status
class CheckSubscriptionStatus extends SubscriptionEvent {}

// ✅ NEW: Load user subscription from backend
class LoadUserSubscription extends SubscriptionEvent {}