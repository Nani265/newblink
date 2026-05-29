import 'package:equatable/equatable.dart';

class UserSearchResult extends Equatable {
  final int id;
  final String name;
  final String email;
  final String role;

  const UserSearchResult({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory UserSearchResult.fromJson(Map<String, dynamic> json) {
    return UserSearchResult(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? '',
    );
  }

  @override
  List<Object?> get props => [id, name, email, role];
}
