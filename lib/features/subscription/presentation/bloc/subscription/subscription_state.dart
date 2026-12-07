part of 'subscription_bloc.dart';

sealed class SubscriptionState extends Equatable {
  const SubscriptionState();

  @override
  List<Object?> get props => [];
}

final class SubscriptionInitial extends SubscriptionState {}

final class SubscriptionLoading extends SubscriptionState {}

final class SubscriptionLoaded extends SubscriptionState {
  final List<ProductDetails> products;

  const SubscriptionLoaded({
    required this.products,
  });

  @override
  List<Object?> get props => [products];
}

final class SubscriptionVerifying extends SubscriptionState {
  const SubscriptionVerifying();
}

final class SubscriptionUserLoaded extends SubscriptionState {
  final SubscriptionModel subscription;

  const SubscriptionUserLoaded(this.subscription);

  @override
  List<Object?> get props => [subscription];
}

final class SubscriptionNoSubscription extends SubscriptionState {
  const SubscriptionNoSubscription();
}

final class SubscriptionPurchaseSuccess extends SubscriptionState {
  final String message;

  const SubscriptionPurchaseSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

final class SubscriptionFailure extends SubscriptionState {
  final String message;

  const SubscriptionFailure(this.message);

  @override
  List<Object?> get props => [message];
}

/// A neutral message for the user (e.g. "no purchase to restore").
final class SubscriptionInfo extends SubscriptionState {
  final String message;

  const SubscriptionInfo(this.message);

  @override
  List<Object?> get props => [message];
}
