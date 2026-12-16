import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

class AppUpdateInfo {
  AppUpdateInfo({
    required this.enabled,
    required this.versionName,
    required this.versionCode,
    required this.minVersionCode,
    required this.changelog,
    required this.downloadUrl,
  });

  /// 软更新开关（可稍后）
  final bool enabled;
  final String versionName;
  final int versionCode;
  /// 低于此 code 强制更新；0 = 不强制
  final int minVersionCode;
  final String changelog;
  final String downloadUrl;

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      enabled: json['enabled'] == true,
      versionName: (json['versionName'] ?? '').toString(),
      versionCode: int.tryParse('${json['versionCode'] ?? 0}') ?? 0,
      minVersionCode: int.tryParse('${json['minVersionCode'] ?? 0}') ?? 0,
      changelog: (json['changelog'] ?? '').toString(),
      downloadUrl: (json['downloadUrl'] ?? '').toString(),
    );
  }

  bool get canInstall =>
      versionCode > 0 && downloadUrl.startsWith('http');

  bool isForceFor(int localCode) =>
      minVersionCode > 0 && localCode < minVersionCode;
}

class AppUpdateService {
  static const _skipKey = 'app_update_skipped_code';

  Future<int> localVersionCode() async {
    final info = await PackageInfo.fromPlatform();
    return int.tryParse(info.buildNumber) ?? 0;
  }

  Future<String> localVersionName() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  Future<AppUpdateInfo?> fetch(Api api) async {
    if (kIsWeb || (!Platform.isAndroid)) return null;
    try {
      final data = await api.get('/api/app/version');
      return AppUpdateInfo.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  Future<int> skippedCode() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt(_skipKey) ?? 0;
  }

  Future<void> skip(int versionCode) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_skipKey, versionCode);
  }

  /// 是否应弹窗。强制更新忽略「稍后」记录。
  Future<bool> shouldPrompt(AppUpdateInfo remote, {bool ignoreSkip = false}) async {
    if (!remote.canInstall) return false;
    final local = await localVersionCode();
    if (remote.versionCode <= local) return false;
    if (remote.isForceFor(local)) return true;
    if (!remote.enabled) return false;
    if (ignoreSkip) return true;
    final skipped = await skippedCode();
    return remote.versionCode > skipped;
  }

  Future<bool> isForceUpdate(AppUpdateInfo remote) async {
    if (!remote.canInstall) return false;
    final local = await localVersionCode();
    return remote.isForceFor(local);
  }

  Future<File> downloadApk(
    String url, {
    required void Function(double progress) onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/jisuxiongmao_update.apk');
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (_) {}
    }

    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req).timeout(const Duration(minutes: 10));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ApiException('下载失败（${res.statusCode}）');
      }
      final total = res.contentLength ?? 0;
      final sink = file.openWrite();
      var received = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress((received / total).clamp(0.0, 1.0));
        } else {
          onProgress(0);
        }
      }
      await sink.close();
      onProgress(1);
      return file;
    } finally {
      client.close();
    }
  }

  Future<bool> ensureInstallPermission() async {
    if (!Platform.isAndroid) return false;
    final status = await Permission.requestInstallPackages.status;
    if (status.isGranted) return true;
    final next = await Permission.requestInstallPackages.request();
    return next.isGranted;
  }

  Future<void> installApk(File file) async {
    final ok = await ensureInstallPermission();
    if (!ok) {
      throw ApiException('请允许「安装未知应用」权限后再试');
    }
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      throw ApiException(
        result.message.isNotEmpty ? result.message : '无法打开安装包',
      );
    }
  }
}
