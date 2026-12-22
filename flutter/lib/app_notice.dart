import 'dart:convert';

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
    this.sort = 0,
  });

  final bool enabled;
  final String id;
  final String title;
  final String content;
  final String banner;
  final bool force;
  final bool showBanner;
  final int sort;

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

    final sortRaw = num.tryParse((json['sort'] ?? '').toString());
    return AppNotice(
      enabled: flag(json['enabled']),
      id: (json['id'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      content: (json['content'] ?? '').toString().trim(),
      banner: (json['banner'] ?? '').toString().trim(),
      force: flag(json['force']),
      showBanner: flag(json['showBanner'] ?? json['show_banner'] ?? true),
      sort: sortRaw?.toInt() ?? 0,
    );
  }

  /// 从公开配置解析 App 公告列表（支持数组 / 单对象 / 旧文案键）
  static List<AppNotice> listFromConfig(
    Map<String, dynamic> all,
    Map<String, String> texts,
  ) {
    final notices = all['notices'];
    dynamic rawApp;
    if (notices is Map) {
      rawApp = notices['app'];
    }

    final out = <AppNotice>[];
    void addOne(dynamic raw) {
      if (raw is Map) {
        final n = AppNotice.fromJson(Map<String, dynamic>.from(raw));
        if (n.usable) out.add(n);
      }
    }

    if (rawApp is List) {
      for (final item in rawApp) {
        addOne(item);
      }
    } else if (rawApp is Map) {
      final items = rawApp['items'];
      if (items is List) {
        for (final item in items) {
          addOne(item);
        }
      } else {
        addOne(rawApp);
      }
    }

    if (out.isEmpty) {
      final legacy = all['notice'];
      if (legacy is Map) addOne(legacy);
    }

    if (out.isEmpty) {
      final fromTexts = AppNotice.fromTexts(texts);
      if (fromTexts.usable) out.add(fromTexts);
    }

    out.sort((a, b) {
      final bySort = a.sort.compareTo(b.sort);
      if (bySort != 0) return bySort;
      return a.id.compareTo(b.id);
    });
    return out;
  }

  factory AppNotice.fromTexts(Map<String, String> texts) {
    String pick(String field) {
      final itemsRaw = texts['notice.app.items'];
      if (itemsRaw != null && itemsRaw.trim().isNotEmpty) {
        try {
          final parsed = jsonDecode(itemsRaw);
          if (parsed is List && parsed.isNotEmpty && parsed.first is Map) {
            final m = Map<String, dynamic>.from(parsed.first as Map);
            return (m[field] ?? m[field == 'show_banner' ? 'showBanner' : field] ?? '')
                .toString();
          }
        } catch (_) {}
      }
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
  static const _readKey = 'notice_read_ids';
  static const _bannerKey = 'notice_banner_hidden_ids';
  static const _readKeyLegacy = 'notice_read_id';
  static const _bannerKeyLegacy = 'notice_banner_hidden_id';

  Future<Set<String>> _loadIds(String key, String legacyKey) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(key);
    final ids = <String>{};
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final parsed = jsonDecode(raw);
        if (parsed is List) {
          for (final e in parsed) {
            final s = e.toString().trim();
            if (s.isNotEmpty) ids.add(s);
          }
        }
      } catch (_) {
        for (final part in raw.split(',')) {
          final s = part.trim();
          if (s.isNotEmpty) ids.add(s);
        }
      }
    }
    final legacy = (p.getString(legacyKey) ?? '').trim();
    if (legacy.isNotEmpty) ids.add(legacy);
    return ids;
  }

  Future<void> _saveIds(String key, Set<String> ids) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(key, jsonEncode(ids.toList()));
  }

  Future<bool> shouldPrompt(AppNotice notice) async {
    if (!notice.usable) return false;
    final read = await _loadIds(_readKey, _readKeyLegacy);
    return !read.contains(notice.id);
  }

  Future<bool> shouldShowBanner(AppNotice notice) async {
    if (!notice.usable || !notice.showBanner) return false;
    final hidden = await _loadIds(_bannerKey, _bannerKeyLegacy);
    return !hidden.contains(notice.id);
  }

  Future<void> markRead(String id) async {
    if (id.trim().isEmpty) return;
    final ids = await _loadIds(_readKey, _readKeyLegacy);
    ids.add(id.trim());
    await _saveIds(_readKey, ids);
  }

  Future<void> hideBanner(String id) async {
    if (id.trim().isEmpty) return;
    final ids = await _loadIds(_bannerKey, _bannerKeyLegacy);
    ids.add(id.trim());
    await _saveIds(_bannerKey, ids);
  }
}
