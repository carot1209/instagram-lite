class UserModel {
  final int id;
  final String username;
  final String email;
  final String fullName;
  final String bio;
  final String avatarUrl;

  const UserModel({
    required this.id,
    required this.username,
    this.email = '',
    this.fullName = '',
    this.bio = '',
    this.avatarUrl = '',
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num).toInt(),
      username: (json['username'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      fullName: (json['full_name'] ?? '') as String,
      bio: (json['bio'] ?? '') as String,
      avatarUrl: (json['avatar_url'] ?? '') as String,
    );
  }
}
