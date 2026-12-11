import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../../../../core/error/error_messages.dart';
import '../../../data/model/subscription_model.dart';
import '../../../domain/usecase/check_subscription_status_usecase.dart';
import '../../../domain/usecase/get_subscriptions_usecase.dart';
import '../../../domain/usecase/get_user_subscription_status_usecase.dart';
import '../../../domain/usecase/purchase_subscription_usecase.dart';
import '../../../domain/usecase/restore_subscription_usecase.dart';
import '../../../domain/usecase/verify_subscription_usecase.dart';

part 'subscription_event.dart';
part 'subscription_state.dart';

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  final GetSubscriptionsUseCase getSubscriptionsUseCase;
  final PurchaseSubscriptionUseCase purchaseSubscriptionUseCase;
  final RestoreSubscriptionUseCase restoreSubscriptionUseCase;
  final VerifySubscriptionUseCase verifySubscriptionUseCase;
  final CheckSubscriptionStatusUseCase checkSubscriptionStatusUseCase;
  final GetUserSubscriptionStatusUseCase getUserSubscriptionStatusUseCase;

  late final StreamSubscription<List<PurchaseDetails>> _purchaseSubscription;

  /// M13: the last loaded Play products / user subscription are cached here.
  /// Before, loading the user status replaced the SubscriptionLoaded state,
  /// so the page always showed "No subscription plans available".
  List<ProductDetails> products = const [];

  /// Why [products] is empty (shown on the page), or null.
  String? productsError;

  SubscriptionModel? userSubscription;

  bool _awaitingRestore = false;

  SubscriptionBloc({
    required this.getSubscriptionsUseCase,
    required this.purchaseSubscriptionUseCase,
    required this.restoreSubscriptionUseCase,
    required this.verifySubscriptionUseCase,
    required this.checkSubscriptionStatusUseCase,
    required this.getUserSubscriptionStatusUseCase,
    required Stream<List<PurchaseDetails>> purchaseStream,
  }) : super(SubscriptionInitial()) {
    on<LoadSubscriptions>(_loadSubscriptions);
    on<BuySubscription>(_buySubscription);
    on<RestorePurchases>(_restorePurchases);
    on<PurchaseUpdated>(_purchaseUpdated);
    
    // ✅ NEW: Handle secure events
    on<VerifyPurchase>(_verifyPurchase);
    on<CheckSubscriptionStatus>(_checkSubscriptionStatus);
    on<LoadUserSubscription>(_loadUserSubscription);

    _purchaseSubscription = purchaseStream.listen((purchases) {
      add(PurchaseUpdated(purchases));
    });
  }

  Future<void> _loadSubscriptions(
    LoadSubscriptions event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(SubscriptionLoading());

    try {
      products = await getSubscriptionsUseCase();
      productsError = null;
    } catch (e) {
      products = const [];
      productsError = _productsErrorMessage(e);
    }
    emit(SubscriptionLoaded(products: products));
  }

  Future<void> _buySubscription(
    BuySubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    try {
      await purchaseSubscriptionUseCase(event.product);
    } catch (e) {
      emit(
        SubscriptionFailure(
          friendlyErrorMessage(e, fallback: 'Could not start the purchase.'),
        ),
      );
    }
  }

  Future<void> _restorePurchases(
    RestorePurchases event,
    Emitter<SubscriptionState> emit,
  ) async {
    _awaitingRestore = true;
    emit(SubscriptionLoading());
    try {
      // M13: on devices without Google Play Billing, restore never
      // answers – say so right away.
      final available = await InAppPurchase.instance.isAvailable().timeout(
        const Duration(seconds: 5),
        onTimeout: () => false,
      );
      if (!available) {
        _awaitingRestore = false;
        emit(
          const SubscriptionInfo(
            'Google Play Billing is not available on this device, '
            'so purchases cannot be restored here.',
          ),
        );
        return;
      }

      await restoreSubscriptionUseCase().timeout(const Duration(seconds: 15));
      // M13: Play only calls back when something was restored. If nothing
      // arrives, tell the user instead of doing nothing.
      await Future<void>.delayed(const Duration(seconds: 4));
      if (_awaitingRestore && !isClosed) {
        _awaitingRestore = false;
        emit(
          const SubscriptionInfo(
            'No previous purchase was found for this Google account.',
          ),
        );
      }
    } catch (e) {
      _awaitingRestore = false;
      emit(
        SubscriptionFailure(
          e is TimeoutException
              ? 'Google Play did not answer. Please try again later.'
              : friendlyErrorMessage(e, fallback: 'Could not restore purchases.'),
        ),
      );
    }
  }

  Future<void> _purchaseUpdated(
    PurchaseUpdated event,
    Emitter<SubscriptionState> emit,
  ) async {
    if (event.purchases.isNotEmpty) _awaitingRestore = false;
    for (final purchase in event.purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          emit(SubscriptionLoading());
          break;

        case PurchaseStatus.purchased:
          // ✅ Auto-verify subscription
          if (purchase.productID.isNotEmpty && 
              purchase.verificationData.serverVerificationData.isNotEmpty) {
            // Emit success message
            emit(const SubscriptionPurchaseSuccess(
              "Purchase successful! Verifying with server...",
            ));
            
            // Trigger verification
            add(VerifyPurchase(
              purchaseToken: purchase.verificationData.serverVerificationData,
              productId: purchase.productID,
            ));
          }
          break;

        case PurchaseStatus.restored:
          // ✅ Auto-verify restored subscription
          if (purchase.productID.isNotEmpty && 
              purchase.verificationData.serverVerificationData.isNotEmpty) {
            emit(const SubscriptionPurchaseSuccess(
              "Purchase restored! Verifying with server...",
            ));
            
            add(VerifyPurchase(
              purchaseToken: purchase.verificationData.serverVerificationData,
              productId: purchase.productID,
            ));
          }
          break;

        case PurchaseStatus.error:
          emit(const SubscriptionFailure("The purchase failed. Please try again."));
          break;

        case PurchaseStatus.canceled:
          emit(const SubscriptionFailure("Purchase cancelled"));
          break;
      }

      if (purchase.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(purchase);
      }
    }
  }

  // ✅ NEW: Verify purchase securely via Firebase Function
  Future<void> _verifyPurchase(
    VerifyPurchase event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(SubscriptionVerifying());

    try {
      await verifySubscriptionUseCase(
        purchaseToken: event.purchaseToken,
        productId: event.productId,
      );
      
      // After successful verification, get user subscription status
      add(LoadUserSubscription());
    } catch (e) {
      emit(
        SubscriptionFailure(
          'We could not verify your purchase yet. '
          '${friendlyErrorMessage(e)} Use "Check Subscription Status" later.',
        ),
      );
    }
  }

  // ✅ NEW: Check subscription status
  Future<void> _checkSubscriptionStatus(
    CheckSubscriptionStatus event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(SubscriptionLoading());

    try {
      await checkSubscriptionStatusUseCase();
      // After checking, load updated status
      add(LoadUserSubscription());
    } catch (e) {
      emit(
        SubscriptionFailure(
          'Could not check your subscription. ${friendlyErrorMessage(e)}',
        ),
      );
    }
  }

  // ✅ NEW: Load user subscription from backend
  Future<void> _loadUserSubscription(
    LoadUserSubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    try {
      final subscription = await getUserSubscriptionStatusUseCase();
      userSubscription = subscription;

      if (subscription != null) {
        emit(SubscriptionUserLoaded(subscription));
      } else {
        emit(const SubscriptionNoSubscription());
      }
    } catch (e) {
      emit(
        SubscriptionFailure(
          'Could not load your subscription. ${friendlyErrorMessage(e)}',
        ),
      );
    }
  }

  String _productsErrorMessage(Object e) {
    final text = e.toString().toLowerCase();
    if (text.contains('unavailable')) {
      return 'Google Play Billing is not available on this device.';
    }
    if (text.contains('no subscriptions')) {
      return 'No plans were returned by Google Play. Plans only appear when '
          'the app is installed from Google Play (e.g. internal testing).';
    }
    return 'Could not load plans from Google Play. ${friendlyErrorMessage(e)}';
  }

  @override
  Future<void> close() {
    _purchaseSubscription.cancel();
    return super.close();
  }
}