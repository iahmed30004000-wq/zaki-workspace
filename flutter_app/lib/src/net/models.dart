/// Who is signed in (`GET /api/me` → `{ user }`). Lenient: a field the server adds never breaks an old app, a missing one has a default.
class Me {
  const Me({
    this.id = '',
    this.username,
    this.email,
    this.name = '',
    this.jobTitle,
    this.rank,
    this.theme,
    this.avatarUrl,
    this.hue,
    this.mustChangePassword = false,
    this.transparencyPending = false,
    this.chatSounds = false,
  });

  final String id;
  final String? username;
  final String? email;
  final String name;
  final String? jobTitle;

  /// OWNER · ADMIN · LEAD · MEMBER · GUEST — the rank the site's menu shows in the capsule; null from an older server or a person with none.
  final String? rank;
  final String? theme;
  final String? avatarUrl;
  final int? hue;
  final bool mustChangePassword;
  final bool transparencyPending;

  /// The company's switch «نغمات الرسائل» (`chatSounds`): the chosen tone sounds for a message in every chat, not only the open one. Absent (an older server): off.
  final bool chatSounds;

  /// The same person with another theme key (what `POST /api/me/theme` saved).
  Me withTheme(String key) => Me(id: id, username: username, email: email, name: name, jobTitle: jobTitle, rank: rank, theme: key, avatarUrl: avatarUrl, hue: hue, mustChangePassword: mustChangePassword, transparencyPending: transparencyPending, chatSounds: chatSounds);

  /// A temporary password or the notice is still owed: the onboarding comes before anything else.
  bool get owesOnboarding => mustChangePassword || transparencyPending;

  factory Me.fromJson(Map<String, dynamic> json) {
    String? s(String k) => json[k] is String ? json[k] as String : null;
    return Me(
      id: s('id') ?? '',
      username: s('username'),
      email: s('email'),
      name: s('name') ?? '',
      jobTitle: s('jobTitle'),
      rank: s('rank'),
      theme: s('theme'),
      avatarUrl: s('avatarUrl'),
      hue: json['hue'] is num ? (json['hue'] as num).toInt() : null,
      mustChangePassword: json['mustChangePassword'] == true,
      transparencyPending: json['transparencyPending'] == true,
      chatSounds: json['chatSounds'] == true,
    );
  }
}

/// `POST /api/auth/login` → `{ ok, next }`; `next` is "/onboarding" while a temporary password or the notice is owed.
class LoginResult {
  const LoginResult({this.ok = false, this.next = '/'});
  final bool ok;
  final String next;

  factory LoginResult.fromJson(Map<String, dynamic> json) => LoginResult(ok: json['ok'] == true, next: json['next'] is String ? json['next'] as String : '/');
}
