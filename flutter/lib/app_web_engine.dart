import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// 全局复用一个 WebView，避免每次打开外链都冷启动内核（体感慢、费流量）。
class AppWebEngine {
  AppWebEngine._();

  static WebViewController? _controller;
  static String _currentUrl = '';
  static var _configured = false;

  static WebViewController get controller {
    _ensure();
    return _controller!;
  }

  static String get currentUrl => _currentUrl;

  static void _ensure() {
    if (_controller != null) return;

    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final c = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF3F4F6));

    _controller = c;
    _configurePlatform(c);
  }

  static Future<void> _configurePlatform(WebViewController c) async {
    if (_configured) return;
    _configured = true;
    try {
      final platform = c.platform;
      if (platform is AndroidWebViewController) {
        await platform.setMediaPlaybackRequiresUserGesture(false);
        // 关闭调试开销；DOM/缓存由系统 WebView 默认策略处理
        AndroidWebViewController.enableDebugging(kDebugMode);
      }
    } catch (_) {
      /* 平台能力差异忽略 */
    }
  }

  /// 加载目标页；同地址且已加载则跳过。
  static Future<void> load(String url, {bool force = false}) async {
    _ensure();
    final raw = url.trim();
    if (raw.isEmpty) return;
    if (!force && _currentUrl == raw) return;
    _currentUrl = raw;
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    // 不额外加 Cache-Control，交给系统 WebView 默认缓存，重复打开更快
    await _controller!.loadRequest(uri);
  }

  /// 离开网页时清空文档，保留内核进程，下次打开更快且少占内存。
  static Future<void> park() async {
    if (_controller == null) return;
    _currentUrl = '';
    try {
      await _controller!.loadRequest(Uri.parse('about:blank'));
    } catch (_) {}
  }

  static Widget buildWidget() {
    _ensure();
    final c = _controller!;
    // Android 默认 Texture 层渲染，一般比 Hybrid Composition 更轻
    if (!kIsWeb && Platform.isAndroid) {
      final platform = c.platform;
      if (platform is AndroidWebViewController) {
        return WebViewWidget.fromPlatformCreationParams(
          params: AndroidWebViewWidgetCreationParams(
            controller: platform,
          ),
        );
      }
    }
    return WebViewWidget(controller: c);
  }
}
