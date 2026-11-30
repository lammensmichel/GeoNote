class User {
  final String id;
  final String username;
  final String? email;
  final String? avatarUrl;
  final bool isAnonymous;

  /// « email » (mot de passe) ou le fournisseur externe (« google.com »).
  /// Un compte non « email » n'a pas de mot de passe.
  final String authProvider;
  final DateTime createdAt;

  /// Compte cree (ou lie) par Google : la suppression se confirme par une
  /// reconnexion Google, pas par un mot de passe.
  bool get hasPassword => authProvider == 'email';

  const User({
    required this.id,
    required this.username,
    this.email,
    this.avatarUrl,
    this.isAnonymous = false,
    this.authProvider = 'email',
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        username: json['username'] as String,
        email: json['email'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        isAnonymous: json['is_anonymous'] as bool? ?? false,
        authProvider: json['auth_provider'] as String? ?? 'email',
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'avatar_url': avatarUrl,
        'is_anonymous': isAnonymous,
        'auth_provider': authProvider,
        'created_at': createdAt.toIso8601String(),
      };
}
