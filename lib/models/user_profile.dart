/// Subscription plan tiers stored in Cloud Firestore `/users/{uid}`.
enum SubscriptionTier {
  free('free'),
  vip('vip');

  const SubscriptionTier(this.dbValue);

  final String dbValue;

  static SubscriptionTier fromDb(String? raw) {
    return raw == 'vip' ? SubscriptionTier.vip : SubscriptionTier.free;
  }
}

/// User profile record synced with Cloud Firestore `/users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.githubUsername,
    required this.subscriptionTier,
    this.avatarUrl,
    this.preferredLocale = 'en',
  });

  final String id;
  final String githubUsername;
  final SubscriptionTier subscriptionTier;
  final String? avatarUrl;
  final String preferredLocale;

  String get displayHandle =>
      githubUsername.startsWith('@') ? githubUsername : '@$githubUsername';

  String get initials {
    final cleaned = githubUsername.replaceAll('@', '').trim();
    if (cleaned.isEmpty) return 'FC';
    final parts = cleaned.split(RegExp(r'[-_\s]+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, cleaned.length >= 2 ? 2 : 1).toUpperCase();
  }

  UserProfile copyWith({
    String? githubUsername,
    SubscriptionTier? subscriptionTier,
    String? avatarUrl,
    String? preferredLocale,
  }) {
    return UserProfile(
      id: id,
      githubUsername: githubUsername ?? this.githubUsername,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      preferredLocale: preferredLocale ?? this.preferredLocale,
    );
  }

  factory UserProfile.fromFirestore(Map<String, dynamic> data, String uid) {
    return UserProfile(
      id: (data['uid'] as String?) ?? uid,
      githubUsername: (data['displayHandle'] as String?) ?? '@developer',
      subscriptionTier:
          SubscriptionTier.fromDb(data['subscriptionTier'] as String?),
      avatarUrl: data['avatarUrl'] as String?,
      preferredLocale: (data['preferredLocale'] as String?) ?? 'en',
    );
  }

  static const UserProfile previewDefault = UserProfile(
    id: 'preview-user',
    githubUsername: 'alex-chen',
    subscriptionTier: SubscriptionTier.free,
  );
}
