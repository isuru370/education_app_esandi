import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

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
      final products = await getSubscriptionsUseCase();
      emit(SubscriptionLoaded(products: products));
    } catch (e) {
      emit(SubscriptionFailure(e.toString()));
    }
  }

  Future<void> _buySubscription(
    BuySubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    try {
      await purchaseSubscriptionUseCase(event.product);
    } catch (e) {
      emit(SubscriptionFailure(e.toString()));
    }
  }

  Future<void> _restorePurchases(
    RestorePurchases event,
    Emitter<SubscriptionState> emit,
  ) async {
    try {
      await restoreSubscriptionUseCase();
    } catch (e) {
      emit(SubscriptionFailure(e.toString()));
    }
  }

  Future<void> _purchaseUpdated(
    PurchaseUpdated event,
    Emitter<SubscriptionState> emit,
  ) async {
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
          emit(SubscriptionFailure(purchase.error?.message ?? "Purchase failed"));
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
      emit(SubscriptionFailure('Failed to verify purchase: $e'));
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
      emit(SubscriptionFailure('Failed to check subscription status: $e'));
    }
  }

  // ✅ NEW: Load user subscription from backend
  Future<void> _loadUserSubscription(
    LoadUserSubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    try {
      final subscription = await getUserSubscriptionStatusUseCase();
      
      if (subscription != null) {
        emit(SubscriptionUserLoaded(subscription));
      } else {
        emit(const SubscriptionNoSubscription());
      }
    } catch (e) {
      emit(SubscriptionFailure('Failed to load subscription: $e'));
    }
  }

  @override
  Future<void> close() {
    _purchaseSubscription.cancel();
    return super.close();
  }
}