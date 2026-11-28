class SubscriptionModel {
  final String uid;

  /// Google Play Product ID
  final String productId;

  /// Google Play Subscription ID
  final String subscriptionId;

  /// Google Play Purchase Token
  final String purchaseToken;

  /// Google Play Order ID
  final String? orderId;

  /// pending | purchased | restored | cancelled | expired
  final String purchaseState;

  /// Auto renew enabled
  final bool isAutoRenewing;

  /// Subscription start date
  final DateTime? startDate;

  /// Subscription expiry date
  final DateTime? expiryDate;

  /// Created at
  final DateTime? createdAt;

  /// Updated at
  final DateTime? updatedAt;

  const SubscriptionModel({
    required this.uid,
    required this.productId,
    required this.subscriptionId,
    required this.purchaseToken,
    this.orderId,
    required this.purchaseState,
    required this.isAutoRenewing,
    this.startDate,
    this.expiryDate,
    this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      "uid": uid,
      "productId": productId,
      "subscriptionId": subscriptionId,
      "purchaseToken": purchaseToken,
      "orderId": orderId,
      "purchaseState": purchaseState,
      "isAutoRenewing": isAutoRenewing,
      "startDate": startDate?.toIso8601String(),
      "expiryDate": expiryDate?.toIso8601String(),
      "createdAt": createdAt?.toIso8601String(),
      "updatedAt": updatedAt?.toIso8601String(),
    };
  }

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionModel(
      uid: json["uid"] as String,
      productId: json["productId"] as String,
      subscriptionId: json["subscriptionId"] as String,
      purchaseToken: json["purchaseToken"] as String,
      orderId: json["orderId"] as String?,
      purchaseState: json["purchaseState"] as String,
      isAutoRenewing: json["isAutoRenewing"] as bool? ?? false,
      startDate: json["startDate"] != null
          ? DateTime.parse(json["startDate"] as String)
          : null,
      expiryDate: json["expiryDate"] != null
          ? DateTime.parse(json["expiryDate"] as String)
          : null,
      createdAt: json["createdAt"] != null
          ? DateTime.parse(json["createdAt"] as String)
          : null,
      updatedAt: json["updatedAt"] != null
          ? DateTime.parse(json["updatedAt"] as String)
          : null,
    );
  }

  SubscriptionModel copyWith({
    String? uid,
    String? productId,
    String? subscriptionId,
    String? purchaseToken,
    String? orderId,
    String? purchaseState,
    bool? isAutoRenewing,
    DateTime? startDate,
    DateTime? expiryDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SubscriptionModel(
      uid: uid ?? this.uid,
      productId: productId ?? this.productId,
      subscriptionId: subscriptionId ?? this.subscriptionId,
      purchaseToken: purchaseToken ?? this.purchaseToken,
      orderId: orderId ?? this.orderId,
      purchaseState: purchaseState ?? this.purchaseState,
      isAutoRenewing: isAutoRenewing ?? this.isAutoRenewing,
      startDate: startDate ?? this.startDate,
      expiryDate: expiryDate ?? this.expiryDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}