import 'package:shared_preferences/shared_preferences.dart';

class AppNotice {
  AppNotice({
    required this.enabled,
    required this.id,
    required this.title,
    required this.content,
    required this.banner,
    required this.force,
    required this.showBanner,
  });

  final bool enabled;
  final String id;
  final String title;
  final String content;
  final String banner;
  final bool force;
  final bool showBanner;

  bool get usable =>
      enabled && id.isNotEmpty && (title.isNotEmpty || content.isNotEmpty);

  String get bannerText {
    final b = banner.trim();
    if (b.isNotEmpty) return b;
    final c = content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (c.length <= 36) return c;
    return '${c.substring(0, 36)}…';
  }

  factory AppNotice.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return AppNotice(
        enabled: false,
        id: '',
        title: '',
        content: '',
        banner: '',
        force: false,
        showBanner: false,
      );
    }
    bool flag(dynamic v) {
      final s = (v ?? '').toString().trim().toLowerCase();
      return s == '1' || s == 'true' || s == 'yes' || s == 'on';
    }

    return AppNotice(
      enabled: flag(json['enabled']),
      id: (json['id'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      content: (json['content'] ?? '').toString().trim(),
      banner: (json['banner'] ?? '').toString().trim(),
      force: flag(json['force']),
      showBanner: flag(json['showBanner'] ?? json['show_banner']),
    );
  }

  factory AppNotice.fromTexts(Map<String, String> texts) {
    String pick(String field) {
      final prefixed = texts['notice.app.$field'];
      if (prefixed != null && prefixed.trim().isNotEmpty) return prefixed;
      final hasApp = texts.keys.any((k) => k.startsWith('notice.app.'));
      if (hasApp) return (texts['notice.app.$field'] ?? '').trim();
      return (texts['notice.$field'] ?? '').trim();
    }

    return AppNotice.fromJson({
      'enabled': pick('enabled'),
      'id': pick('id'),
      'title': pick('title'),
      'content': pick('content'),
      'banner': pick('banner'),
      'force': pick('force'),
      'showBanner': pick('show_banner'),
    });
  }
}

class AppNoticeStore {
  static const _readKey = 'notice_read_id';
  static const _bannerKey = 'notice_banner_hidden_id';

  Future<bool> shouldPrompt(AppNotice notice) async {
    if (!notice.usable) return false;
    final p = await SharedPreferences.getInstance();
    final read = p.getString(_readKey) ?? '';
    return read != notice.id;
  }

  Future<bool> shouldShowBanner(AppNotice notice) async {
    if (!notice.usable || !notice.showBanner) return false;
    final p = await SharedPreferences.getInstance();
    final hidden = p.getString(_bannerKey) ?? '';
    return hidden != notice.id;
  }

  Future<void> markRead(String id) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_readKey, id);
  }

  Future<void> hideBanner(String id) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_bannerKey, id);
  }
}
