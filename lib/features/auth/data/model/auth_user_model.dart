class AuthUserModel {
  final String? uid;
  final String? fullName;
  final String email;
  final String? phoneNumber;
  final DateTime? birthday;

  /// User Role
  final String userType;

  /// Premium Status
  final bool isPremium;

  /// Account Status
  final bool isEmailVerified;
  final bool isActive;

  /// Admin can switch the AI Assistant off for this user.
  /// Only admins write this field (not part of [toJson]).
  final bool aiEnabled;

  /// Metadata
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AuthUserModel({
    this.uid,
    this.fullName,
    required this.email,
    this.phoneNumber,
    this.birthday,
    this.userType = "user",
    this.isPremium = false,
    this.isEmailVerified = false,
    this.isActive = true,
    this.aiEnabled = true,
    this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      "uid": uid,
      "fullName": fullName,
      "email": email,
      "phoneNumber": phoneNumber,
      "birthday": birthday?.toIso8601String(),
      "userType": userType,
      "isPremium": isPremium,
      "isEmailVerified": isEmailVerified,
      "isActive": isActive,
      "createdAt": createdAt?.toIso8601String(),
      "updatedAt": updatedAt?.toIso8601String(),
    };
  }

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    return AuthUserModel(
      uid: json["uid"] as String?,
      fullName: json["fullName"] as String?,
      email: json["email"] as String,
      phoneNumber: json["phoneNumber"] as String?,
      birthday: json["birthday"] != null
          ? DateTime.parse(json["birthday"] as String)
          : null,
      userType: json["userType"] as String? ?? "user",
      isPremium: json["isPremium"] as bool? ?? false,
      isEmailVerified: json["isEmailVerified"] as bool? ?? false,
      isActive: json["isActive"] as bool? ?? true,
      aiEnabled: json["aiEnabled"] as bool? ?? true,
      createdAt: json["createdAt"] != null
          ? DateTime.parse(json["createdAt"] as String)
          : null,
      updatedAt: json["updatedAt"] != null
          ? DateTime.parse(json["updatedAt"] as String)
          : null,
    );
  }

  AuthUserModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phoneNumber,
    DateTime? birthday,
    String? userType,
    bool? isPremium,
    bool? isEmailVerified,
    bool? isActive,
    bool? aiEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AuthUserModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      birthday: birthday ?? this.birthday,
      userType: userType ?? this.userType,
      isPremium: isPremium ?? this.isPremium,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      isActive: isActive ?? this.isActive,
      aiEnabled: aiEnabled ?? this.aiEnabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
