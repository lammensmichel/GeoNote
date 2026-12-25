class ReactionSummary {
  final String emoji;
  final int count;
  final bool reacted;

  const ReactionSummary({
    required this.emoji,
    required this.count,
    this.reacted = false,
  });

  factory ReactionSummary.fromJson(Map<String, dynamic> json) =>
      ReactionSummary(
        emoji: json['emoji'] as String,
        count: json['count'] as int? ?? 0,
        reacted: json['reacted'] as bool? ?? false,
      );
}

class Message {
  final String id;
  final String userId;
  final String username;
  final String content;
  final double latitude;
  final double longitude;
  final String visibility;
  final List<String> hashtags;
  final int likesCount;
  final int commentsCount;
  final double? distanceMeters;
  final DateTime createdAt;
  final String messageType;
  final DateTime? expiresAt;
  final int mysteryRadius;
  final DateTime? scheduledAt;
  final int unlocksCount;
  final List<ReactionSummary> reactions;

  /// Accroche d'un message mystere, visible avant l'ouverture ('' si aucune).
  final String teaser;

  /// Auteur = compte officiel GeoNote (badge « GeoNote »).
  final bool authorOfficial;

  /// Note d'une campagne sponsorisee en cours (etiquette « Sponsorise · commerce »).
  final bool isSponsored;

  /// Nom du commerce de la campagne ('' si la note n'est pas sponsorisee).
  final String advertiserName;

  /// Campagne de la note sponsorisee ('' sinon) ; servira au comptage (#7).
  final String campaignId;

  const Message({
    required this.id,
    required this.userId,
    required this.username,
    required this.content,
    required this.latitude,
    required this.longitude,
    this.visibility = 'public',
    this.hashtags = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.distanceMeters,
    required this.createdAt,
    this.messageType = 'standard',
    this.expiresAt,
    this.mysteryRadius = 50,
    this.scheduledAt,
    this.unlocksCount = 0,
    this.reactions = const [],
    this.teaser = '',
    this.authorOfficial = false,
    this.isSponsored = false,
    this.advertiserName = '',
    this.campaignId = '',
  });

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        username: json['username'] as String,
        content: json['content'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        visibility: json['visibility'] as String? ?? 'public',
        hashtags: (json['hashtags'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        likesCount: json['likes_count'] as int? ?? 0,
        commentsCount: json['comments_count'] as int? ?? 0,
        distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
        createdAt: DateTime.parse(json['created_at'] as String),
        messageType: json['message_type'] as String? ?? 'standard',
        expiresAt: json['expires_at'] != null
            ? DateTime.parse(json['expires_at'] as String)
            : null,
        mysteryRadius: json['mystery_radius'] as int? ?? 50,
        scheduledAt: json['scheduled_at'] != null
            ? DateTime.parse(json['scheduled_at'] as String)
            : null,
        unlocksCount: json['unlocks_count'] as int? ?? 0,
        reactions: (json['reactions'] as List<dynamic>?)
                ?.map((e) => ReactionSummary.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
        teaser: json['teaser'] as String? ?? '',
        authorOfficial: json['author_official'] as bool? ?? false,
        isSponsored: json['is_sponsored'] as bool? ?? false,
        advertiserName: json['advertiser_name'] as String? ?? '',
        campaignId: json['campaign_id'] as String? ?? '',
      );

  bool get isMystery => messageType == 'mystery';
  bool get isCapsule => messageType == 'capsule';
  bool get isEphemeral => expiresAt != null;
  bool get isLocked => isMystery && content == '???';

  bool get isCapsuleRevealed => isCapsule && scheduledAt != null && DateTime.now().isAfter(scheduledAt!);
  bool get isCapsulePending => isCapsule && scheduledAt != null && DateTime.now().isBefore(scheduledAt!);
}
