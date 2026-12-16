import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_update.dart';

/// 安装设备 ID + 启动心跳（失败静默，不影响主流程）。
class StatsHeartbeat {
  static const _deviceKey = 'stats_device_id';
  static const _lastSentKey = 'stats_heartbeat_at_ms';
  static const throttle = Duration(minutes: 5);

  final AppUpdateService _appUpdate = AppUpdateService();
  DateTime? _lastSentMemory;

  Future<String> deviceId() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getString(_deviceKey);
    if (id != null && id.length >= 8) return id;
    id = _newUuid();
    await p.setString(_deviceKey, id);
    return id;
  }

  Future<void> ping(Api api, {String? inviteCode, bool force = false}) async {
    if (kIsWeb) return;
    try {
      if (!force && !(await _shouldSend())) return;
      final id = await deviceId();
      final version = await _appUpdate.localVersionName();
      final code = await _appUpdate.localVersionCode();
      final body = <String, dynamic>{
        'deviceId': id,
        'platform': _platform(),
        'appVersion': version,
        'versionCode': code,
      };
      final invite = inviteCode?.trim();
      if (invite != null && invite.isNotEmpty) {
        body['inviteCode'] = invite.toUpperCase();
      }
      await api.post('/api/stats/heartbeat', body);
      await _markSent();
    } catch (_) {
      // 统计失败不影响使用
    }
  }

  Future<bool> _shouldSend() async {
    final now = DateTime.now();
    if (_lastSentMemory != null &&
        now.difference(_lastSentMemory!) < throttle) {
      return false;
    }
    final p = await SharedPreferences.getInstance();
    final ms = p.getInt(_lastSentKey) ?? 0;
    if (ms > 0) {
      final last = DateTime.fromMillisecondsSinceEpoch(ms);
      if (now.difference(last) < throttle) {
        _lastSentMemory = last;
        return false;
      }
    }
    return true;
  }

  Future<void> _markSent() async {
    final now = DateTime.now();
    _lastSentMemory = now;
    final p = await SharedPreferences.getInstance();
    await p.setInt(_lastSentKey, now.millisecondsSinceEpoch);
  }

  String _platform() {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'other';
  }

  String _newUuid() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}
