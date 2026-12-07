import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../model/subscription_model.dart';

abstract class SubscriptionRemoteDatasource {
  Future<List<ProductDetails>> getSubscriptions();

  Future<bool> isAvailable();

  Future<void> buySubscription(ProductDetails product);

  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<void> restorePurchases();

  // ✅ NEW: Verify subscription via Firebase Function
  Future<void> verifySubscription({
    required String purchaseToken,
    required String productId,
  });

  // ✅ NEW: Check subscription status via Firebase Function
  Future<void> checkSubscriptionStatus();

  // ✅ NEW: Get user subscription status via Firebase Function
  Future<SubscriptionModel?> getUserSubscriptionStatus();

  // ⚠️ DEPRECATED: Remove these methods (keep for backward compatibility temporarily)
  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<void> saveSubscription(SubscriptionModel subscription);

  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<SubscriptionModel?> getSubscription(String uid);

  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<void> updateSubscription(SubscriptionModel subscription);

  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<void> deleteSubscription(String uid);
}

class SubscriptionRemoteDatasourceImpl
    implements SubscriptionRemoteDatasource {
  final InAppPurchase _inAppPurchase;
  final FirebaseFirestore firestore;
  final FirebaseAuth firebaseAuth;
  final FirebaseFunctions functions;  // ✅ Now correctly typed

  SubscriptionRemoteDatasourceImpl({
    InAppPurchase? inAppPurchase,
    FirebaseFirestore? firestore,
    FirebaseAuth? firebaseAuth,
    FirebaseFunctions? functions,  // ✅ Correct type
  }) : _inAppPurchase = inAppPurchase ?? InAppPurchase.instance,
       firestore = firestore ?? FirebaseFirestore.instance,
       firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
       functions = functions ??
           FirebaseFunctions.instanceFor(
             region: "asia-south1",
           );

  static const Set<String> _productIds = {
    'premium_monthly',
  };

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      _inAppPurchase.purchaseStream;

  @override
  Future<bool> isAvailable() async {
    return await _inAppPurchase.isAvailable();
  }

  @override
  Future<List<ProductDetails>> getSubscriptions() async {
    final available = await isAvailable();

    if (!available) {
      throw Exception("Google Play Billing is unavailable");
    }

    final response = await _inAppPurchase.queryProductDetails(_productIds);

    if (response.error != null) {
      throw Exception(response.error!.message);
    }

    if (response.productDetails.isEmpty) {
      throw Exception("No subscriptions found.");
    }

    return response.productDetails;
  }

  @override
  Future<void> buySubscription(ProductDetails product) async {
    final purchaseParam = PurchaseParam(
      productDetails: product,
    );

    await _inAppPurchase.buyNonConsumable(
      purchaseParam: purchaseParam,
    );
  }

  @override
  Future<void> restorePurchases() async {
    await _inAppPurchase.restorePurchases();
  }

  // ============================================================
  // ✅ NEW SECURE METHODS - Use Firebase Functions
  // ============================================================

  @override
  Future<void> verifySubscription({
    required String purchaseToken,
    required String productId,
  }) async {
    final uid = firebaseAuth.currentUser?.uid;

    if (uid == null) {
      throw Exception("User not authenticated");
    }

    try {
      // ✅ Correct way to call Firebase Function
      final HttpsCallable callable = functions.httpsCallable('verifySubscription');
      
      final HttpsCallableResult result = await callable.call({
        'purchaseToken': purchaseToken,
        'productId': productId,
      });

      // Log success
      debugPrint('✅ Subscription verified successfully: ${result.data}');
    } catch (e) {
      debugPrint('❌ Subscription verification failed: $e');
      throw Exception('Failed to verify subscription: $e');
    }
  }

  @override
  Future<void> checkSubscriptionStatus() async {
    final uid = firebaseAuth.currentUser?.uid;

    if (uid == null) {
      throw Exception("User not authenticated");
    }

    try {
      final HttpsCallable callable = functions.httpsCallable('checkSubscriptionStatus');
      
      final HttpsCallableResult result = await callable.call({
        'purchaseToken': uid, // Backend uses this to find latest subscription
      });

      debugPrint('✅ Subscription status checked: ${result.data}');
    } catch (e) {
      debugPrint('❌ Subscription status check failed: $e');
      throw Exception('Failed to check subscription status: $e');
    }
  }

  @override
  Future<SubscriptionModel?> getUserSubscriptionStatus() async {
    final uid = firebaseAuth.currentUser?.uid;

    if (uid == null) {
      throw Exception("User not authenticated");
    }

    try {
      final HttpsCallable callable = functions.httpsCallable('getUserSubscriptionStatus');
      
      final HttpsCallableResult result = await callable.call({
        'uid': uid,
      });

      if (result.data == null) {
        return null;
      }

      final data = Map<String, dynamic>.from(result.data as Map);
      
      // Map backend response to SubscriptionModel
      return SubscriptionModel(
        uid: uid,
        productId: data['productId'] ?? '',
        subscriptionId: data['subscriptionId'] ?? '',
        purchaseToken: data['purchaseToken'] ?? '',
        orderId: data['orderId'],
        purchaseState: data['isActive'] == true ? 'purchased' : 'expired',
        isAutoRenewing: data['autoRenewing'] ?? false,
        startDate: data['startDate'] != null 
            ? DateTime.tryParse(data['startDate']) 
            : null,
        expiryDate: data['expiryDate'] != null 
            ? DateTime.tryParse(data['expiryDate']) 
            : null,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    } catch (e) {
      debugPrint('❌ Get user subscription status failed: $e');
      return null;
    }
  }

  // ============================================================
  // ⚠️ DEPRECATED METHODS - Keep for backward compatibility
  // ============================================================

  @override
  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<void> saveSubscription(
    SubscriptionModel subscription,
  ) async {
    // ⚠️ This method should NOT be used in production
    // Kept only for backward compatibility
    
    final batch = firestore.batch();

    final subscriptionRef = firestore
        .collection("subscriptions")
        .doc(subscription.uid);

    batch.set(
      subscriptionRef,
      subscription.toJson(),
      SetOptions(merge: true),
    );

    final userRef = firestore
        .collection("users")
        .doc(subscription.uid);

    batch.update(userRef, {
      "isPremium": true,
      "updatedAt": DateTime.now().toIso8601String(),
    });

    await batch.commit();
    
    debugPrint('⚠️ DEPRECATED: saveSubscription() called. Use verifySubscription() instead.');
  }

  @override
  @Deprecated('Use getUserSubscriptionStatus() instead.')
  Future<SubscriptionModel?> getSubscription(
    String uid,
  ) async {
    // ⚠️ This method should NOT be used in production
    // Kept only for backward compatibility
    
    final doc = await firestore
        .collection("subscriptions")
        .doc(uid)
        .get();

    if (!doc.exists) {
      return null;
    }

    debugPrint('⚠️ DEPRECATED: getSubscription() called. Use getUserSubscriptionStatus() instead.');
    
    return SubscriptionModel.fromJson(doc.data()!);
  }

  @override
  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<void> updateSubscription(
    SubscriptionModel subscription,
  ) async {
    // ⚠️ This method should NOT be used in production
    // Kept only for backward compatibility
    
    final batch = firestore.batch();

    batch.update(
      firestore.collection("subscriptions").doc(subscription.uid),
      subscription.toJson(),
    );

    batch.update(
      firestore.collection("users").doc(subscription.uid),
      {
        "isPremium":
            subscription.purchaseState == "purchased",
        "updatedAt": DateTime.now().toIso8601String(),
      },
    );

    await batch.commit();
    
    debugPrint('⚠️ DEPRECATED: updateSubscription() called. Use verifySubscription() instead.');
  }

  @override
  @Deprecated('Use verifySubscription() instead. Direct Firestore writes are insecure.')
  Future<void> deleteSubscription(
    String uid,
  ) async {
    // ⚠️ This method should NOT be used in production
    // Kept only for backward compatibility
    
    final batch = firestore.batch();

    batch.delete(
      firestore.collection("subscriptions").doc(uid),
    );

    batch.update(
      firestore.collection("users").doc(uid),
      {
        "isPremium": false,
        "updatedAt": DateTime.now().toIso8601String(),
      },
    );

    await batch.commit();
    
    debugPrint('⚠️ DEPRECATED: deleteSubscription() called. Use verifySubscription() instead.');
  }
}