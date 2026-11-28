class RegisterUserModel {
  final String fullName;
  final String email;
  final String password; // Only for registration
  final String? phoneNumber;
  final DateTime? birthday;

  const RegisterUserModel({
    required this.fullName,
    required this.email,
    required this.password,
    this.phoneNumber,
    this.birthday,
  });

  Map<String, dynamic> toJson() {
    return {
      "fullName": fullName,
      "email": email,
      "phoneNumber": phoneNumber,
      "birthday": birthday?.toIso8601String(),
    };
  }

  factory RegisterUserModel.fromJson(Map<String, dynamic> json) {
    return RegisterUserModel(
      fullName: json["fullName"] as String,
      email: json["email"] as String,
      password: json["password"] as String,
      phoneNumber: json["phoneNumber"] as String?,
      birthday: json["birthday"] != null
          ? DateTime.parse(json["birthday"] as String)
          : null,
    );
  }
}