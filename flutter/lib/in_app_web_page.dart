import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'app_web_engine.dart';
import 'store.dart';
import 'ui.dart';

/// 应用内打开 http/https 外链：顶栏返回/刷新，底栏可改用系统浏览器。
class InAppWebPage extends StatefulWidget {
  const InAppWebPage({super.key, required this.store});
  final Store store;

  @override
  State<InAppWebPage> createState() => _InAppWebPageState();
}

class _InAppWebPageState extends State<InAppWebPage> {
  var _loading = true;
  var _progress = 0;
  String _title = '';
  String _urlHost = '';
  String _boundUrl = '';

  Store get store => widget.store;
  WebViewController get _controller => AppWebEngine.controller;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
    _bindChrome();
    _applyUrl(force: true);
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    // 清空回调，避免 park/下一次加载时打到已销毁 State
    _controller.setNavigationDelegate(NavigationDelegate());
    AppWebEngine.park();
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    if (store.route != 'webview') return;
    final next = store.webUrl.trim();
    if (next.isNotEmpty && next != _boundUrl) {
      _applyUrl(force: true);
    }
  }

  void _bindChrome() {
    _controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (req) async {
          final u = req.url.trim();
          if (u.startsWith('weixin://') ||
              u.startsWith('wechat://') ||
              u.startsWith('wxminiprog://')) {
            try {
              await launchUrl(Uri.parse(u),
                  mode: LaunchMode.externalApplication);
            } catch (_) {
              if (mounted) store.show('请安装微信后重试');
            }
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _loading = p < 100;
          });
        },
        onPageStarted: (url) {
          if (!mounted) return;
          final u = Uri.tryParse(url);
          setState(() {
            _loading = true;
            _progress = 0;
            if (u != null && u.host.isNotEmpty) _urlHost = u.host;
          });
        },
        onPageFinished: (url) async {
          if (!mounted) return;
          String pageTitle = '';
          try {
            pageTitle = (await _controller.getTitle())?.trim() ?? '';
          } catch (_) {}
          final u = Uri.tryParse(url);
          if (!mounted) return;
          setState(() {
            _loading = false;
            _progress = 100;
            if (pageTitle.isNotEmpty && pageTitle != 'about:blank') {
              _title = pageTitle;
            }
            if (u != null && u.host.isNotEmpty) _urlHost = u.host;
          });
        },
        onWebResourceError: (_) {
          if (!mounted) return;
          setState(() => _loading = false);
        },
      ),
    );
  }

  Future<void> _applyUrl({bool force = false}) async {
    final raw = store.webUrl.trim();
    final uri = Uri.tryParse(raw);
    _boundUrl = raw;
    setState(() {
      _loading = true;
      _progress = 0;
      _title = store.webTitle.trim().isNotEmpty
          ? store.webTitle.trim()
          : (uri?.host.isNotEmpty == true ? uri!.host : '网页');
      _urlHost = uri?.host.isNotEmpty == true ? uri!.host : raw;
    });
    _bindChrome();
    await AppWebEngine.load(raw, force: force);
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _progress = 0;
    });
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFBFC),
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: Row(
            children: [
              IconBtn(icon: Icons.chevron_left, onTap: store.back),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      _title.isEmpty ? '网页' : _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _urlHost,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: ink2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconBtn(icon: Icons.refresh, onTap: _reload),
            ],
          ),
        ),
        if (_loading)
          LinearProgressIndicator(
            value: _progress > 0 && _progress < 100 ? _progress / 100 : null,
            minHeight: 2,
            backgroundColor: line,
            color: accent,
          ),
        Expanded(
          child: ColoredBox(
            color: const Color(0xFFF3F4F6),
            child: AppWebEngine.buildWidget(),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: const BoxDecoration(
            color: paper,
            border: Border(top: BorderSide(color: line)),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  '外链在应用内打开 · 点返回继续用 App',
                  style: TextStyle(fontSize: 11, color: ink2, height: 1.4),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  side: const BorderSide(color: line),
                  backgroundColor: bg,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  minimumSize: const Size(0, 34),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
                onPressed: () => store.openExternalBrowser(),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.open_in_browser, size: 14),
                    SizedBox(width: 4),
                    Text('浏览器打开'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
