class UserModel {
  final int id;
  final String name;
  final String lastName;
  final String email;
  final String phone;
  final String phoneCode;
  final String profilePic;
  final String fleetImage;
  final String role;
  final int status;
  final bool isApi;
  final String apiUrl;
  final int interval;
  final DateTime? emailVerifiedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserModel({
    required this.id,
    required this.name,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.phoneCode,
    required this.profilePic,
    required this.fleetImage,
    required this.role,
    required this.status,
    required this.isApi,
    required this.apiUrl,
    required this.interval,
    this.emailVerifiedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      lastName: json['last_name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      phoneCode: json['phone_code'] ?? '',
      profilePic: json['profile_pic'] ?? '',
      fleetImage: json['fleet_image'] ?? json['fleet_logo'] ?? '',
      role: json['role'] ?? 'user',
      status: json['status'] ?? 0,
      isApi: json['is_api'] ?? false,
      apiUrl: json['api_url'] ?? '',
      interval: json['interval'] ?? 0,
      emailVerifiedAt: json['email_verified_at'] != null
          ? DateTime.parse(json['email_verified_at'])
          : null,
      createdAt: DateTime.parse(json['created_at'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(json['updated_at'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'last_name': lastName,
      'email': email,
      'phone': phone,
      'phone_code': phoneCode,
      'profile_pic': profilePic,
      'fleet_image': fleetImage,
      'role': role,
      'status': status,
      'is_api': isApi,
      'api_url': apiUrl,
      'interval': interval,
      'email_verified_at': emailVerifiedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  String get fullName => '$name $lastName'.trim();

  /// Role constants - direct mapping to database values
  static const String roleAdmin = 'admin';
  static const String roleFleetOwner = 'fleet_owner';
  static const String roleManufacturer = 'manufacturer';
  static const String roleInstallation = 'installation';
  static const String roleSales = 'sales';

  /// Role checks - direct mapping (no swapping):
  /// - admin@sapience.com (role='admin') -> isAdmin=true -> AdminShell (full access)
  /// - fleet@sapience.com (role='fleet_owner') -> isFleetOwner=true -> FleetOwnerShell
  /// - manufacturer users -> only see Manufacturing dashboard
  /// - installation users -> only see Installation dashboard
  /// - sales users -> only see Sales dashboard
  bool get isAdmin => role == roleAdmin;
  bool get isFleetOwner => role == roleFleetOwner;
  bool get isManufacturer => role == roleManufacturer;
  bool get isInstallation => role == roleInstallation;
  bool get isSales => role == roleSales;
  
  /// Check if user has a specialized role (not admin or fleet owner)
  bool get hasSpecializedRole => isManufacturer || isInstallation || isSales;
}

class AuthResponseModel {
  final UserModel user;
  final String accessToken;
  final String tokenType;
  final int expiresIn;

  AuthResponseModel({
    required this.user,
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
  });

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    return AuthResponseModel(
      user: UserModel.fromJson(json['user']),
      accessToken: json['access_token'] ?? '',
      tokenType: json['token_type'] ?? 'bearer',
      expiresIn: json['expires_in'] ?? 0,
    );
  }
}
