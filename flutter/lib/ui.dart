import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:video_player/video_player.dart';

import 'api.dart';
import 'cover_cache.dart';
import 'store.dart';
import 'in_app_web_page.dart';
import 'mp_jump_page.dart';
import 'motion_widgets.dart';
import 'teleprompter_script_page.dart';
import 'teleprompter_shoot_page.dart';
import 'tools_local.dart';

const ink = Color(0xFF1F2328);
const ink2 = Color(0xFF5B6470);
const line = Color(0xFFEEF0F3);
const paper = Colors.white;
const bg = Color(0xFFF5F6F8);
const primary = Color(0xFF2B2B2B);
const accent = Color(0xFF3FAE5A);
const accentSoft = Color(0xFFE7F6EB);
const warn = Color(0xFFF2994A);
const warnSoft = Color(0xFFFFF4E8);

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.store});
  final Store store;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Store get store => widget.store;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onStore());
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    if (_dialogOpen) return;
    if (store.updatePrompt != null && !store.updateDownloading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showUpdateDialog());
      return;
    }
    if (store.noticePrompt != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showNoticeDialog());
      return;
    }
    if (store.adGatePrompt) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showAdGateDialog());
      return;
    }
    if (store.noAdGuidePrompt) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _showNoAdGuideDialog());
    }
  }

  Future<void> _showAdGateDialog() async {
    if (!mounted || _dialogOpen || !store.adGatePrompt) return;
    _dialogOpen = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          titlePadding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: warnSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('下载提示',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: warn)),
              ),
              const SizedBox(height: 10),
              const Text('次数已用完',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ],
          ),
          content: const Text(
            '看广告可再下 1 次；开通会员后免广告、可加速。',
            style: TextStyle(fontSize: 13, color: ink2, height: 1.55),
          ),
          actions: [
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          store.watchAdThenDownload();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF2F3F5),
                          foregroundColor: ink,
                          minimumSize: const Size(0, 44),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('看广告下载',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          store.openVipFromAdGate();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('开通免广告',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    store.dismissAdGate();
                  },
                  child: const Text('取消',
                      style: TextStyle(color: ink2, fontSize: 13)),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (store.adGatePrompt) store.dismissAdGate();
    _dialogOpen = false;
    if (mounted) _onStore();
  }

  Future<void> _showNoAdGuideDialog() async {
    if (!mounted || _dialogOpen || !store.noAdGuidePrompt) return;
    _dialogOpen = true;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          titlePadding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: warnSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('下载完成',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: warn)),
              ),
              const SizedBox(height: 10),
              const Text('开通会员，下次免广告',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ],
          ),
          content: const Text(
            '刚才已通过广告完成下载。开通后无限解析、免看广告，还可加速下载。',
            style: TextStyle(fontSize: 13, color: ink2, height: 1.55),
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      store.dismissNoAdGuide();
                      store.go('vip');
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('开通免广告',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      store.dismissNoAdGuide();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF2F3F5),
                      foregroundColor: ink,
                      minimumSize: const Size(0, 44),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('知道了',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (store.noAdGuidePrompt) store.dismissNoAdGuide();
    _dialogOpen = false;
  }

  Future<void> _showUpdateDialog() async {
    if (!mounted || _dialogOpen) return;
    final info = store.updatePrompt;
    if (info == null) return;
    _dialogOpen = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return PopScope(
          canPop: !store.updateForce,
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final downloading = store.updateDownloading;
              final progress = store.updateProgress;
              final force = store.updateForce;
              return AlertDialog(
                title: Text(
                  force
                      ? '当前版本已停用，请更新到 ${info.versionName}'
                      : '发现新版本 ${info.versionName}',
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FA),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        info.changelog.trim().isEmpty
                            ? (force
                                ? '此版本已不再维护，请更新到最新版后继续使用。'
                                : '有新版本可用，是否更新？')
                            : info.changelog,
                        style: const TextStyle(
                            fontSize: 12, color: ink2, height: 1.65),
                      ),
                    ),
                    if (downloading) ...[
                      const SizedBox(height: 16),
                      LinearProgressIndicator(
                          value: progress > 0 ? progress : null),
                      const SizedBox(height: 8),
                      Text(
                        progress > 0
                            ? '下载中 ${(progress * 100).toStringAsFixed(0)}%'
                            : '准备下载…',
                        style: const TextStyle(color: ink2, fontSize: 12),
                      ),
                    ],
                  ],
                ),
                actions: [
                  if (!downloading && !force)
                    TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        store.dismissAppUpdate();
                      },
                      child: const Text('稍后'),
                    ),
                  FilledButton(
                    onPressed: downloading
                        ? null
                        : () async {
                            await store.downloadAndInstallUpdate();
                            if (ctx.mounted &&
                                store.updatePrompt == null &&
                                !store.updateDownloading) {
                              Navigator.of(ctx).pop();
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(downloading ? '下载中' : '立即更新'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    _dialogOpen = false;
    // 强制更新未完成则再次弹出；否则再检查公告
    if (mounted) _onStore();
  }

  Future<void> _showNoticeDialog() async {
    if (!mounted || _dialogOpen) return;
    final info = store.noticePrompt;
    if (info == null) return;
    _dialogOpen = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: !info.force,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: warnSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '公告',
                  style: TextStyle(
                    color: warn,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                info.title.isEmpty ? '系统公告' : info.title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: SingleChildScrollView(
              child: Text(
                info.content.isEmpty ? '暂无内容' : info.content,
                style: const TextStyle(color: ink2, fontSize: 13, height: 1.55),
              ),
            ),
          ),
          actions: [
            if (!info.force)
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  store.dismissNoticeLater();
                },
                child: const Text('稍后', style: TextStyle(color: ink2)),
              ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                store.dismissNoticeRead();
              },
              child: const Text('知道了'),
            ),
          ],
        );
      },
    );
    _dialogOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final page = switch (store.route) {
      'login' => LoginPage(store: store),
      'preview' => PreviewPage(store: store),
      'player' => PlayerPage(store: store),
      'downloads' => DownloadsPage(store: store),
      'me' => MePage(store: store),
      'tasks' => TasksPage(store: store),
      'settings' => SettingsPage(store: store),
      'set-password' => SetPasswordPage(store: store),
      'bind-email' => BindEmailPage(store: store),
      'redeem' => RedeemPage(store: store),
      'vip' => VipPage(store: store),
      'member' => MemberPage(store: store),
      'affiliate' => AffiliatePage(store: store),
      'affiliate_promotions' => PromotionListPage(store: store),
      'feedback' => FeedbackPage(store: store),
      'doc' => DocPage(store: store),
      'tools' => ToolsPage(store: store),
      'tool' => ToolWorkPage(
          key: ValueKey('${store.toolId}|${store.toolSeedPath ?? ''}'),
          store: store),
      'teleprompter' => TeleprompterScriptPage(store: store),
      'teleprompter_shoot' => TeleprompterShootPage(store: store),
      'messages' => MessagesPage(store: store),
      'webview' => InAppWebPage(store: store),
      'mp-jump' => MpJumpPage(store: store),
      _ => HomePage(store: store),
    };
    return PopScope(
      canPop: !store.canNavigateBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        store.handleSystemBack();
      },
      child: Scaffold(
        backgroundColor:
            store.route == 'teleprompter_shoot' ? Colors.black : bg,
        // 底部安全区垫进 TabBar 内部，避免导航栏下方再留一条空白（iPhone 常见）
        body: SafeArea(
          top: store.route != 'teleprompter_shoot',
          bottom: false,
          child: Builder(
            builder: (context) {
              final showTab = store.route != 'login' &&
                  store.route != 'teleprompter_shoot' &&
                  store.route != 'webview' &&
                  store.route != 'mp-jump';
              final bottomInset = MediaQuery.paddingOf(context).bottom;
              return Stack(
                children: [
                  Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                              bottom: showTab ? 0 : bottomInset),
                          child: _EdgeSwipeBack(
                            key: ValueKey(store.route),
                            enabled: store.canNavigateBack,
                            onBack: store.handleSystemBack,
                            child: page,
                          ),
                        ),
                      ),
                      if (showTab) TabBarX(store: store),
                    ],
                  ),
                  if (store.toast != null)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: EdgeInsets.only(
                            bottom: 96 + (showTab ? 0 : bottomInset)),
                        child: Material(
                          color: const Color(0xEB1F2328),
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 10),
                            child: Text(store.toast!,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13)),
                          ),
                        ),
                      ),
                    ),
                  if (store.loginPrompt) _LoginPrompt(store: store),
                  if (store.payQr != null) _PayQrDialog(store: store),
                ],
              );
            },
          ),
        ),
        bottomSheet: store.showWithdraw ? WithdrawSheet(store: store) : null,
      ),
    );
  }
}

/// 左缘右拖跟随返回：短拖回弹，远拖/快甩彻底返回上一页。
class _EdgeSwipeBack extends StatefulWidget {
  const _EdgeSwipeBack(
      {super.key,
      required this.child,
      required this.enabled,
      required this.onBack});
  final Widget child;
  final bool enabled;
  final bool Function() onBack;

  @override
  State<_EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<_EdgeSwipeBack>
    with SingleTickerProviderStateMixin {
  static const _edgeWidth = 28.0;
  late final AnimationController _ctrl;
  Animation<double>? _drive;
  double _drag = 0;
  bool _tracking = false;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this)
      ..addListener(() {
        final drive = _drive;
        if (drive == null || !mounted) return;
        setState(() => _drag = drive.value);
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double get _pageWidth {
    final w = MediaQuery.sizeOf(context).width;
    return w > 0 ? w : 1;
  }

  Future<void> _animateTo(double target, {VoidCallback? onDone}) async {
    _animating = true;
    _tracking = false;
    final begin = _drag;
    final distance = (target - begin).abs().clamp(1.0, _pageWidth);
    final ms = (180 + distance / _pageWidth * 160).round().clamp(180, 360);
    _drive = Tween<double>(begin: begin, end: target).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
    );
    _ctrl.duration = Duration(milliseconds: ms);
    await _ctrl.forward(from: 0);
    if (!mounted) return;
    _animating = false;
    _drive = null;
    setState(() => _drag = target <= 0 ? 0 : target);
    onDone?.call();
  }

  void _finish(double velocity) {
    if (_animating) return;
    final w = _pageWidth;
    final commit = _drag > w * 0.32 || velocity > 700;
    if (commit) {
      _animateTo(w, onDone: () {
        widget.onBack();
        if (mounted) setState(() => _drag = 0);
      });
    } else {
      _animateTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final w = _pageWidth;
    final progress = (_drag / w).clamp(0.0, 1.0);
    final hitWidth = _tracking || _drag > 0 ? w : _edgeWidth;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (progress > 0)
          Positioned.fill(
            child: ColoredBox(
              color: const Color(0xFF111827)
                  .withOpacity(0.16 + progress * 0.14),
            ),
          ),
        Transform.translate(
          offset: Offset(_drag, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: progress > 0
                  ? [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.18 * progress),
                        blurRadius: 18,
                        offset: const Offset(-6, 0),
                      ),
                    ]
                  : null,
            ),
            child: widget.child,
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: hitWidth,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) {
              if (_animating) return;
              // 热区初始仅左缘 28；起势后扩大为全宽跟手
              if (_ctrl.isAnimating) _ctrl.stop();
              setState(() => _tracking = true);
            },
            onHorizontalDragUpdate: (details) {
              if (!_tracking || _animating) return;
              setState(() {
                _drag = (_drag + details.delta.dx).clamp(0.0, w);
              });
            },
            onHorizontalDragEnd: (details) {
              if (!_tracking || _animating) return;
              _finish(details.primaryVelocity ?? 0);
            },
            onHorizontalDragCancel: () {
              if (!_tracking || _animating) return;
              _finish(0);
            },
          ),
        ),
      ],
    );
  }
}

class _PayQrDialog extends StatelessWidget {
  const _PayQrDialog({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final url = store.payQr ?? '';
    return Material(
      color: const Color(0x99000000),
      child: Center(
        child: Container(
          width: 300,
          margin: const EdgeInsets.symmetric(horizontal: 28),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('微信扫码支付',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('请打开微信扫一扫，支付成功后会自动开通',
                  style: TextStyle(color: ink2, fontSize: 12),
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              QrImageView(data: url, size: 220, backgroundColor: Colors.white),
              const SizedBox(height: 8),
              const Text('等待支付结果…',
                  style: TextStyle(color: ink2, fontSize: 12)),
              const SizedBox(height: 10),
              TextButton(onPressed: store.closePayQr, child: const Text('关闭')),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.black45,
        child: Center(
          child: Container(
            width: 280,
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            decoration: BoxDecoration(
                color: paper, borderRadius: BorderRadius.circular(20)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('需要登录',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const Text('解析视频前请先登录或注册账号',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ink2, fontSize: 13, height: 1.5)),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: store.dismissLoginPrompt,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ink2,
                          side: const BorderSide(color: line),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: store.openLogin,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('去登录'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TabBarX extends StatelessWidget {
  const TabBarX({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      ('home', '首页', Icons.home_outlined),
      ('downloads', '下载', Icons.download_outlined),
      ('tools', '工具', Icons.build_outlined),
      ('me', '我的', Icons.person_outline),
    ];
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
          color: paper, border: Border(top: BorderSide(color: line))),
      // 把 Home Indicator 区域画进底栏，底栏贴屏幕底，不再多一条灰/白空白
      padding: EdgeInsets.only(top: 6, bottom: 8 + bottom),
      child: Row(
        children: [
          for (final tab in tabs)
            Expanded(
              child: InkWell(
                onTap: () => store.tab(tab.$1),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(tab.$3, color: _on(tab.$1) ? primary : ink2),
                    Text(tab.$2,
                        style: TextStyle(
                            fontSize: 11,
                            color: _on(tab.$1) ? primary : ink2,
                            fontWeight: _on(tab.$1)
                                ? FontWeight.w700
                                : FontWeight.w400)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool _on(String id) {
    if (store.route == id) return true;
    if (id == 'me' &&
        [
          'vip',
          'member',
          'affiliate',
          'affiliate_promotions',
          'tasks',
          'redeem',
          'feedback',
          'doc',
          'login'
        ].contains(store.route)) return true;
    if (id == 'tools' &&
        (store.route == 'tool' ||
            store.route == 'teleprompter' ||
            store.route == 'teleprompter_shoot')) {
      return true;
    }
    return false;
  }
}

class PageScroll extends StatelessWidget {
  const PageScroll({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [child],
    );
  }
}

class CenterBar extends StatelessWidget {
  const CenterBar(
      {super.key,
      required this.title,
      this.onBack,
      this.action,
      this.onAction,
      this.actionWidget});
  final String title;
  final VoidCallback? onBack;
  final IconData? action;
  final VoidCallback? onAction;
  final Widget? actionWidget;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
          if (onBack != null)
            Align(
                alignment: Alignment.centerLeft,
                child: IconBtn(icon: Icons.chevron_left, onTap: onBack!)),
          if (actionWidget != null)
            Align(alignment: Alignment.centerRight, child: actionWidget!)
          else if (action != null)
            Align(
                alignment: Alignment.centerRight,
                child: IconBtn(icon: action!, onTap: onAction ?? () {})),
        ],
      ),
    );
  }
}

class IconBtn extends StatelessWidget {
  const IconBtn({super.key, required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: line)),
        child: Icon(icon, size: 20, color: ink),
      ),
    );
  }
}

class PandaMark extends StatelessWidget {
  const PandaMark({super.key, this.size = 30, this.rounded = true});
  final double size;
  /// 首页品牌用圆角；头像等需铺满圆形容器时用直角。
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
        size: Size.square(size), painter: _PandaPainter(rounded: rounded));
  }
}

class _PandaPainter extends CustomPainter {
  _PandaPainter({required this.rounded});
  final bool rounded;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width;
    final black = Paint()..color = primary;
    final white = Paint()..color = Colors.white;
    if (rounded) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r * 0.3)),
          black);
    } else {
      canvas.drawRect(Offset.zero & size, black);
    }
    canvas.drawCircle(Offset(r * 0.22, r * 0.16), r * 0.16, black);
    canvas.drawCircle(Offset(r * 0.78, r * 0.16), r * 0.16, black);
    canvas.drawOval(
        Rect.fromLTWH(r * 0.18, r * 0.36, r * 0.64, r * 0.46), white);
    canvas.drawCircle(Offset(r * 0.38, r * 0.55), r * 0.055, black);
    canvas.drawCircle(Offset(r * 0.62, r * 0.55), r * 0.055, black);
  }

  @override
  bool shouldRepaint(covariant _PandaPainter oldDelegate) =>
      oldDelegate.rounded != rounded;
}

class Cta extends StatelessWidget {
  const Cta(
      {super.key,
      required this.text,
      required this.onTap,
      this.color = primary,
      this.icon});
  final String text;
  final VoidCallback onTap;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
            backgroundColor: color,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16))),
        onPressed: onTap,
        icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
        label: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

void copyText(Store store, String text) {
  Clipboard.setData(ClipboardData(text: text));
  store.show('已复制');
}

class LoginPage extends StatelessWidget {
  const LoginPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final tab = store.authTab;
    final isReset = tab == 'reset';
    final isCode = tab == 'code';
    final isPassword = tab == 'password';
    final title = isReset
        ? '找回密码'
        : (isCode ? '验证码登录' : '密码登录');
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconBtn(icon: Icons.chevron_left, onTap: store.back),
        ),
        const SizedBox(height: 12),
        const Center(child: PandaMark(size: 64)),
        const SizedBox(height: 12),
        const Center(
            child: Text('极速喵',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
        Center(
            child:
                Text(title, style: const TextStyle(color: ink2, fontSize: 13))),
        const SizedBox(height: 18),
        if (!isReset)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                for (final item in [
                  ('code', '验证码登录'),
                  ('password', '密码登录'),
                ])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => store.setAuthTab(item.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tab == item.$1 ? paper : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: tab == item.$1
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: tab == item.$1 ? primary : ink2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (!isReset) const SizedBox(height: 18),
        if (isCode)
          Field(
              label: '手机号',
              value: store.phone,
              hint: '请输入手机号',
              onChanged: (v) => store.phone = v),
        if (isPassword || isReset)
          Field(
              label: isReset ? '手机号或邮箱' : '邮箱或手机号',
              value: store.phone,
              hint: isReset ? '可用绑定邮箱找回密码' : '请输入邮箱或手机号',
              onChanged: (v) => store.phone = v),
        if (isCode || isReset)
          Field(
            label: '验证码',
            value: store.code,
            hint: '请输入验证码',
            onChanged: (v) => store.code = v,
            suffix: _CodeButton(store: store),
          ),
        if (isPassword)
          Field(
            label: '密码',
            value: store.password,
            hint: '至少 6 位',
            obscureText: !store.showPassword,
            onChanged: (v) => store.password = v,
            suffix: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: store.toggleShowPassword,
              icon: Icon(
                store.showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: ink2,
              ),
            ),
          ),
        if (isReset) ...[
          Field(
            label: '新密码',
            value: store.password,
            hint: '至少 6 位',
            obscureText: !store.showPassword,
            onChanged: (v) => store.password = v,
            suffix: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: store.toggleShowPassword,
              icon: Icon(
                store.showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: ink2,
              ),
            ),
          ),
          Field(
            label: '确认密码',
            value: store.password2,
            hint: '再次输入密码',
            obscureText: !store.showPassword,
            onChanged: (v) => store.password2 = v,
          ),
        ],
        if (isCode)
          Field(
              label: '邀请码（选填）',
              value: store.inviteInput,
              hint: '填写有效邀请码可领 1 日会员',
              onChanged: (v) => store.inviteInput = v),
        const SizedBox(height: 4),
        _LegalAgreeRow(store: store),
        const SizedBox(height: 12),
        MorphCta(
          text: isReset ? '重置密码并登录' : '登录',
          color: accent,
          busy: store.busy,
          onTap: store.busy
              ? () {}
              : (isReset
                  ? store.resetPassword
                  : isCode
                      ? store.loginByCode
                      : store.loginByPassword),
        ),
        const SizedBox(height: 4),
        if (!isReset)
          Center(
            child: TextButton(
              onPressed: () => store.setAuthTab('reset'),
              child: const Text('忘记密码', style: TextStyle(color: ink2)),
            ),
          ),
        if (isReset)
          Center(
            child: TextButton(
              onPressed: () => store.setAuthTab('code'),
              child: const Text('返回登录', style: TextStyle(color: ink2)),
            ),
          ),
      ],
    );
  }
}

class _LegalAgreeRow extends StatelessWidget {
  const _LegalAgreeRow({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 22,
          height: 22,
          child: Checkbox(
            value: store.agreeLegal,
            onChanged: (_) => store.toggleAgreeLegal(),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            side: const BorderSide(color: Color(0xFFC5CAD3), width: 1.5),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            checkColor: Colors.white,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              GestureDetector(
                onTap: store.toggleAgreeLegal,
                child: const Text('我已阅读并同意',
                    style: TextStyle(fontSize: 12, color: ink2, height: 1.5)),
              ),
              GestureDetector(
                onTap: () => store.openDoc('legal.agreement', '用户服务协议'),
                child: const Text('《用户服务协议》',
                    style: TextStyle(fontSize: 12, color: accent, height: 1.5)),
              ),
              const Text('与',
                  style: TextStyle(fontSize: 12, color: ink2, height: 1.5)),
              GestureDetector(
                onTap: () => store.openDoc('legal.privacy', '隐私政策'),
                child: const Text('《隐私政策》',
                    style: TextStyle(fontSize: 12, color: accent, height: 1.5)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class DocPage extends StatelessWidget {
  const DocPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final body = store.t(store.docKey, '暂无内容，请先在管理后台「设置 → 用户协议」中填写。');
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: store.docTitle, onBack: store.back),
          Text(body,
              style: const TextStyle(fontSize: 14, height: 1.7, color: ink)),
        ],
      ),
    );
  }
}

class _CodeButton extends StatelessWidget {
  const _CodeButton({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final cooling = store.codeLeft > 0;
    final sending = store.codeSending;
    final enabled = !cooling && !sending;
    final label = cooling ? '${store.codeLeft}s' : (sending ? '发送中…' : '获取验证码');
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: TextButton(
        onPressed: enabled ? store.sendCode : null,
        style: TextButton.styleFrom(
          foregroundColor: accent,
          disabledForegroundColor: ink2,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class Field extends StatefulWidget {
  const Field({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.maxLines = 1,
    this.obscureText = false,
    this.suffix,
  });
  final String label;
  final String value;
  final String hint;
  final ValueChanged<String> onChanged;
  final int maxLines;
  final bool obscureText;
  final Widget? suffix;

  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final TextEditingController controller =
      TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(Field oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != controller.text) controller.text = widget.value;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.label, style: const TextStyle(color: ink2, fontSize: 13)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            maxLines: widget.obscureText ? 1 : widget.maxLines,
            obscureText: widget.obscureText,
            style: const TextStyle(color: ink, fontSize: 15),
            cursorColor: accent,
            onChanged: widget.onChanged,
            decoration: _inputDeco(widget.hint, suffix: widget.suffix),
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDeco(String hint, {Widget? suffix}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFF9AA3AD), fontSize: 15),
    filled: true,
    fillColor: paper,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    suffixIcon: suffix,
    suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line)),
    enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line, width: 1.5)),
    focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: accent, width: 1.5)),
  );
}

/// 工具页选项芯片：强制深色字，避免 Material3 选中态字色看不见。
Widget _toolChip({
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
}) {
  return ChoiceChip(
    label: Text(
      label,
      style: TextStyle(
        color: selected ? accent : ink,
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    selected: selected,
    onSelected: onSelected,
    selectedColor: accentSoft,
    backgroundColor: paper,
    side: BorderSide(color: selected ? accent.withOpacity(0.45) : line),
    showCheckmark: false,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.compact,
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final recent = store.downloads.take(2).toList();
    final u = store.user ?? {};
    final isVip = u['vipActive'] == true || u['isVip'] == true;
    final hasUnread = store.noticeBannerVisible && store.notice != null;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PandaMark(size: 30),
                    SizedBox(width: 7),
                    Text('极速',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w800)),
                    Text('喵',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: accent)),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconBtn(
                        icon: Icons.notifications_none_rounded,
                        onTap: () => store.go('messages'),
                      ),
                      if (hasUnread)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: warn,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (store.showUpdateBanner) ...[
            const SizedBox(height: 4),
            _HomeUpdateBanner(store: store),
            const SizedBox(height: 10),
          ],
          HomeCarousel(store: store),
          const SizedBox(height: 12),
          _HomeParseBox(store: store),
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 6),
            child: Text('下载模式',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          Row(
            children: [
              Expanded(
                child: _ModeTile(
                  icon: Icons.download_outlined,
                  title: '普通下载',
                  sub: store.t('download.normal_short', '每日送次数'),
                  badge: '免费',
                  badgeColor: accent,
                  onTap: store.pasteAndParse,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ModeTile(
                  icon: Icons.bolt,
                  iconBg: accentSoft,
                  iconColor: accent,
                  title: '加速下载',
                  sub: isVip
                      ? store.t('download.fast_short', '会员专享')
                      : store.t('download.fast_paywall_short', '开通会员'),
                  badge: 'VIP',
                  badgeColor: warn,
                  onTap: store.openFastDownloadEntry,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Row(
              children: [
                const Expanded(
                    child: Text('最近下载',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700))),
                TextButton(
                    onPressed: () => store.tab('downloads'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('全部 ›',
                        style: TextStyle(color: ink2, fontSize: 12))),
              ],
            ),
          ),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('还没有下载记录',
                  style: TextStyle(color: ink2, fontSize: 12)),
            ),
          for (final item in recent)
            InfoCard(
              dense: true,
              icon: Icons.play_arrow,
              thumb: CoverThumb(
                  cacheKey: 'dl_${item['id']}',
                  url: (item['coverUrl'] ?? '').toString(),
                  width: 44,
                  height: 33),
              title: (item['title'] ?? '未命名视频').toString(),
              sub:
                  '${(item['platform'] ?? '视频')} · ${item['status'] == 'completed' ? '已完成' : '${item['progress'] ?? 0}%'}',
              badge: item['status'] == 'completed'
                  ? '完成'
                  : '${item['progress'] ?? 0}%',
              badgeColor: item['status'] == 'completed' ? accent : warn,
              onTap: () {
                if (item['status'] == 'completed') {
                  store.openDownloadItem(item);
                } else {
                  store.tab('downloads');
                }
              },
            ),
        ],
      ),
    );
  }
}

class HomeCarousel extends StatefulWidget {
  const HomeCarousel({super.key, required this.store});
  final Store store;

  @override
  State<HomeCarousel> createState() => _HomeCarouselState();
}

class _HomeCarouselState extends State<HomeCarousel> {
  final PageController _controller = PageController();
  int _index = 0;
  Timer? _timer;

  static const _fallbackColors = <List<Color>>[
    [Color(0xFF2B2B2B), Color(0xFF1C1C1C), Color(0xFF245C34)],
    [Color(0xFF3A2A1A), Color(0xFF2B2B2B), Color(0xFF8A5A22)],
    [Color(0xFF1A2A3A), Color(0xFF1C1C1C), Color(0xFF2A5A7A)],
  ];

  List<_CarouselSlide> get _slides {
    final remote = widget.store.homeCarousel;
    if (remote.isNotEmpty) {
      return [
        for (var i = 0; i < remote.length; i++)
          _CarouselSlide(
            tag: (remote[i]['tag'] ?? '').toString(),
            title: (remote[i]['title'] ?? '').toString(),
            sub: (remote[i]['sub'] ?? '').toString(),
            imageUrl: (remote[i]['imageUrl'] ?? '').toString(),
            colors: _fallbackColors[i % _fallbackColors.length],
            detail: (remote[i]['detail'] ?? '').toString(),
            linkType: (remote[i]['linkType'] ?? 'none').toString(),
            link: (remote[i]['link'] ?? '').toString(),
            onTap: () {
              final lt = (remote[i]['linkType'] ?? 'none').toString();
              if (lt == 'mp') {
                widget.store.openCarouselLink(remote[i]);
                return;
              }
              _showCarouselDetail(
                context,
                remote[i],
                colors: _fallbackColors[i % _fallbackColors.length],
              );
            },
          ),
      ];
    }
    final platforms = widget.store
        .t('download.platforms', '抖音 / 快手 / B站 / 小红书 / 视频号');
    return [
      _CarouselSlide(
        tag: '活动',
        title: '开通会员解锁加速',
        sub: '长视频多线程提速 · 无限次解析',
        detail: '开通会员后可使用加速下载，长视频多线程提速，并享受无限次解析。',
        imageUrl: '',
        linkType: 'route',
        link: 'vip',
        colors: _fallbackColors[0],
        onTap: () => _showCarouselDetail(
          context,
          {
            'tag': '活动',
            'title': '开通会员解锁加速',
            'detail': '开通会员后可使用加速下载，长视频多线程提速，并享受无限次解析。',
            'imageUrl': '',
            'linkType': 'route',
            'link': 'vip',
          },
          colors: _fallbackColors[0],
        ),
      ),
      _CarouselSlide(
        tag: '福利',
        title: '新用户赠送解析次数',
        sub: widget.store.t(
            'download.normal_rule', '用完可每日补给 · 也可看广告续次'),
        detail: '新用户赠送解析次数，用完后可每日补给；也可在任务中心看广告续次（不限次数）。',
        imageUrl: '',
        linkType: 'route',
        link: 'member',
        colors: _fallbackColors[1],
        onTap: () => _showCarouselDetail(
          context,
          {
            'tag': '福利',
            'title': '新用户赠送解析次数',
            'detail': '新用户赠送解析次数，用完后可每日补给；也可在任务中心看广告续次（不限次数）。',
            'imageUrl': '',
            'linkType': 'route',
            'link': 'member',
          },
          colors: _fallbackColors[1],
        ),
      ),
      _CarouselSlide(
        tag: '支持',
        title: '多平台一键提取',
        sub: platforms.replaceAll('/', ' / ').replaceAll('、', ' / '),
        detail: '支持抖音、快手、B站、小红书、视频号等平台，粘贴分享链接即可提取。',
        imageUrl: '',
        linkType: 'none',
        link: '',
        colors: _fallbackColors[2],
        onTap: () => _showCarouselDetail(
          context,
          {
            'tag': '支持',
            'title': '多平台一键提取',
            'detail': '支持抖音、快手、B站、小红书、视频号等平台，粘贴分享链接即可提取。',
            'imageUrl': '',
            'linkType': 'none',
            'link': '',
          },
          colors: _fallbackColors[2],
        ),
      ),
    ];
  }

  Future<void> _showCarouselDetail(
    BuildContext context,
    Map<String, dynamic> item, {
    required List<Color> colors,
  }) async {
    final title = (item['title'] ?? '').toString().trim();
    final tag = (item['tag'] ?? '').toString().trim();
    final detail = (item['detail'] ?? item['content'] ?? item['sub'] ?? '')
        .toString()
        .trim();
    final imageUrl = (item['imageUrl'] ?? '').toString().trim();
    final linkType = (item['linkType'] ?? 'none').toString();
    final link = (item['link'] ?? '').toString().trim();
    final hasAction =
        linkType == 'mp' || (linkType != 'none' && link.isNotEmpty);
    final actionLabel = linkType == 'mp' ? '去小程序使用' : '去看看';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (ctx) {
        final maxW = MediaQuery.of(ctx).size.width - 48;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW.clamp(0, 420)),
            child: Material(
              color: paper,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              elevation: 12,
              shadowColor: Colors.black26,
              child: Stack(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 118,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (imageUrl.isNotEmpty)
                              Image.network(
                                imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: colors,
                                    ),
                                  ),
                                ),
                              )
                            else
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: colors,
                                  ),
                                ),
                              ),
                            if (imageUrl.isNotEmpty)
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x33000000),
                                      Color(0x99000000),
                                    ],
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 44, 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (tag.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.18),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  if (tag.isNotEmpty) const SizedBox(height: 8),
                                  Text(
                                    title.isEmpty ? '详情' : title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220),
                              child: SingleChildScrollView(
                                child: Text(
                                  detail.isEmpty ? '暂无更多说明' : detail,
                                  style: const TextStyle(
                                      color: ink2, fontSize: 13, height: 1.7),
                                ),
                              ),
                            ),
                            if (hasAction) ...[
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 44,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    widget.store.openCarouselLink(item);
                                  },
                                  child: Text(actionLabel),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.black.withOpacity(0.28),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(ctx).pop(),
                        child: const SizedBox(
                          width: 32,
                          height: 32,
                          child: Icon(Icons.close, size: 18, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final slides = _slides;
      if (slides.length <= 1) return;
      final next = (_index + 1) % slides.length;
      _controller.animateToPage(next,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    if (slides.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 108,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final s = slides[i];
                final hasImage = s.imageUrl.isNotEmpty;
                return GestureDetector(
                  onTap: s.onTap,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (hasImage)
                        Image.network(
                          s.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: s.colors,
                              ),
                            ),
                          ),
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: s.colors,
                            ),
                          ),
                        ),
                      if (hasImage)
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x33000000),
                                Color(0x99000000),
                              ],
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (s.tag.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(s.tag,
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 10)),
                              ),
                            const Spacer(),
                            if (s.title.isNotEmpty)
                              Text(s.title,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800)),
                            if (s.sub.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(s.sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Colors.white.withOpacity(0.75),
                                      fontSize: 12)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (slides.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: i == _index ? 14 : 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(
                          color: i == _index
                              ? Colors.white
                              : Colors.white.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CarouselSlide {
  const _CarouselSlide({
    required this.tag,
    required this.title,
    required this.sub,
    required this.detail,
    required this.imageUrl,
    required this.linkType,
    required this.link,
    required this.colors,
    required this.onTap,
  });
  final String tag;
  final String title;
  final String sub;
  final String detail;
  final String imageUrl;
  final String linkType;
  final String link;
  final List<Color> colors;
  final VoidCallback onTap;
}

class _HomeParseBox extends StatefulWidget {
  const _HomeParseBox({required this.store});
  final Store store;

  @override
  State<_HomeParseBox> createState() => _HomeParseBoxState();
}

class _HomeParseBoxState extends State<_HomeParseBox> {
  Store get store => widget.store;
  bool _promptScheduled = false;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeSoftPrompt());
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
    _maybeSoftPrompt();
  }

  Future<void> _maybeSoftPrompt() async {
    if (_promptScheduled || !mounted) return;
    final u = store.user;
    if (u == null || store.token.isEmpty) return;
    final isVip = u['vipActive'] == true || u['isVip'] == true;
    if (isVip) return;
    final left = store.remainingQuota();
    if (left < 0 || left > 2) return;

    final p = await prefs();
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final key = 'quota_soft_prompt_$day';
    if (p.getBool(key) == true) return;

    _promptScheduled = true;
    await p.setBool(key, true);
    if (!mounted) return;
    await _showQuotaDialog(left);
  }

  Future<void> _showQuotaDialog(int left) async {
    final empty = left <= 0;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          titlePadding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: warnSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  empty ? '次数已用完' : '次数提醒',
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: warn),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                empty ? '次数已用完' : '次数快用完了',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: Text(
            empty
                ? '开通会员可无限解析，或去小程序看广告续次数（愿看即可）'
                : '还剩 $left 次，可开通会员无限用，或去小程序看广告续次数',
            style: const TextStyle(fontSize: 13, color: ink2, height: 1.55),
          ),
          actions: [
            Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          store.go('vip');
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('开通会员',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          store.openMpWatchAd();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF2F3F5),
                          foregroundColor: ink,
                          minimumSize: const Size(0, 44),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('看广告续次',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('稍后再说',
                      style: TextStyle(color: ink2, fontSize: 13)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = store.user;
    final loggedIn = store.token.isNotEmpty && u != null;
    final isVip = loggedIn &&
        (u['vipActive'] == true || u['isVip'] == true);
    final left = store.remainingQuota();
    final showQuota = loggedIn && !isVip;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
        gradient: const LinearGradient(
          begin: Alignment(-0.8, -1),
          end: Alignment(0.6, 1),
          colors: [Color(0xFF323232), Color(0xFF1C1C1C), Color(0xFF171717)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          if (showQuota) ...[
            _QuotaBar(
              remaining: left < 0 ? 0 : left,
              onTap: left <= 2 ? () => _showQuotaDialog(left < 0 ? 0 : left) : null,
            ),
            const SizedBox(height: 10),
          ],
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            alignment: Alignment.topLeft,
            child: _LinkField(store: store),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _ParseActionBtn(
                label: '清空内容',
                icon: Icons.delete_outline,
                filled: false,
                onDark: true,
                onTap: store.clearLink,
              ),
              const SizedBox(width: 8),
              _ParseActionBtn(
                label: '粘贴解析',
                icon: Icons.content_paste_rounded,
                filled: true,
                onDark: true,
                onTap: store.pasteAndParse,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuotaBar extends StatelessWidget {
  const _QuotaBar({required this.remaining, this.onTap});
  final int remaining;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final danger = remaining <= 0;
    final warnState = !danger && remaining <= 2;
    final border = danger
        ? const Color(0x4DE25B4A)
        : warnState
            ? const Color(0x47F2994A)
            : Colors.white.withOpacity(0.1);
    final bgGrad = danger
        ? [
            const Color(0x29E25B4A),
            Colors.white.withOpacity(0.04),
          ]
        : warnState
            ? [
                const Color(0x29F2994A),
                Colors.white.withOpacity(0.04),
              ]
            : [
                Colors.white.withOpacity(0.09),
                Colors.white.withOpacity(0.04),
              ];
    final numColor = danger
        ? const Color(0xFFFF9A8C)
        : warnState
            ? const Color(0xFFFFC46E)
            : Colors.white;
    final unitColor = danger
        ? const Color(0xB8FFB4A8)
        : warnState
            ? const Color(0xB8FFD4A0)
            : Colors.white.withOpacity(0.5);
    final onDot = danger
        ? const Color(0xFFE25B4A)
        : warnState
            ? const Color(0xFFF2994A)
            : accent;
    const maxDots = 5;
    final filled = remaining.clamp(0, maxDots);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: bgGrad,
            ),
          ),
          child: Row(
            children: [
              const Text(
                '今日剩余解析',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0x7AFFFFFF),
                ),
              ),
              const SizedBox(width: 7),
              Row(
                children: [
                  for (var i = 0; i < maxDots; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < filled
                            ? onDot
                            : Colors.white.withOpacity(0.14),
                      ),
                    ),
                  ],
                ],
              ),
              const Spacer(),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$remaining',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: numColor,
                        height: 1,
                      ),
                    ),
                    TextSpan(
                      text: ' 次',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: unitColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 解析预览页浅色剩余次数条
class _PreviewQuotaChip extends StatelessWidget {
  const _PreviewQuotaChip({required this.remaining});
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final left = remaining < 0 ? 0 : remaining;
    final danger = left <= 0;
    final warnState = !danger && left <= 2;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: danger
            ? const Color(0xFFFFF1EF)
            : warnState
                ? warnSoft
                : const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: danger
              ? const Color(0x47E25B4A)
              : warnState
                  ? const Color(0x47F2994A)
                  : line,
        ),
      ),
      child: Row(
        children: [
          const Text(
            '今日剩余解析',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ink2,
            ),
          ),
          const Spacer(),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$left',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: danger
                        ? const Color(0xFFE25B4A)
                        : warnState
                            ? warn
                            : ink,
                  ),
                ),
                TextSpan(
                  text: ' 次',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: danger
                        ? const Color(0xFFE25B4A)
                        : warnState
                            ? warn
                            : ink2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ParseActionBtn extends StatelessWidget {
  const _ParseActionBtn({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onTap,
    this.onDark = false,
  });
  final String label;
  final IconData icon;
  final bool filled;
  final bool onDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 深色解析区：清空用浅色描边按钮，避免白底深字看不清
    final ghostFg = onDark ? const Color(0xB8FFFFFF) : ink2;
    final ghostBorder =
        onDark ? const Color(0x2EFFFFFF) : line;
    return Material(
      color: filled
          ? Colors.transparent
          : (onDark ? Colors.transparent : paper),
      borderRadius: BorderRadius.circular(999),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: filled ? null : Border.all(color: ghostBorder),
            gradient: filled
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF4BBF68), Color(0xFF3FAE5A)],
                  )
                : null,
            boxShadow: filled
                ? [
                    BoxShadow(
                      color: accent.withOpacity(0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    )
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: filled ? Colors.white : ghostFg),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: filled ? Colors.white : ghostFg,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.sub,
    required this.badge,
    required this.badgeColor,
    required this.onTap,
    this.iconBg = const Color(0xFFF2F3F5),
    this.iconColor = ink,
  });
  final IconData icon;
  final String title;
  final String sub;
  final String badge;
  final Color badgeColor;
  final VoidCallback onTap;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: paper,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: line),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.15)),
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: ink2, fontSize: 10, height: 1.2)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(badge,
                    style: TextStyle(
                        color: badgeColor,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        height: 1.1)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final notice = store.notice;
    final unread = store.noticeBannerVisible && notice != null;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: '消息', onBack: store.back),
          const SizedBox(height: 8),
          if (notice == null || !notice.usable)
            const Padding(
              padding: EdgeInsets.only(top: 48),
              child: Center(
                child: Text('暂无消息', style: TextStyle(color: ink2, fontSize: 13)),
              ),
            )
          else
            Material(
              color: unread ? const Color(0xFFFFFDF9) : paper,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  store.openNoticeDialog();
                  store.dismissNoticeBanner();
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: unread ? const Color(0xFFF3D9B8) : line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (unread)
                            Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: const BoxDecoration(
                                color: warn,
                                shape: BoxShape.circle,
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: warnSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('公告',
                                style: TextStyle(
                                    color: warn,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ),
                          const Spacer(),
                          const Text('系统',
                              style: TextStyle(color: ink2, fontSize: 11)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        notice.title.isEmpty ? '系统公告' : notice.title,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notice.bannerText.isNotEmpty
                            ? notice.bannerText
                            : (notice.content.isEmpty
                                ? '暂无内容'
                                : notice.content),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: ink2, fontSize: 12, height: 1.45),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LinkField extends StatefulWidget {
  const _LinkField({required this.store});
  final Store store;

  @override
  State<_LinkField> createState() => _LinkFieldState();
}

class _LinkFieldState extends State<_LinkField> with WidgetsBindingObserver {
  late final TextEditingController controller =
      TextEditingController(text: widget.store.link);

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_syncFromStore);
    _fillFromClipboard();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _fillFromClipboard();
  }

  void _syncFromStore() {
    if (!mounted) return;
    final next = store.link;
    if (controller.text == next) return;
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  Future<void> _fillFromClipboard() async {
    if (!mounted || controller.text.trim().isNotEmpty) return;
    final filled = await store.tryFillLinkFromClipboard();
    if (filled && mounted) {
      controller.text = store.link;
    }
  }

  @override
  void dispose() {
    store.removeListener(_syncFromStore);
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: 2,
      minLines: 2,
      // 深色输入区：白字 + 浅色占位（对齐设计稿）
      style: const TextStyle(
          color: Colors.white, fontSize: 14, height: 1.45),
      cursorColor: accent,
      keyboardAppearance: Brightness.dark,
      decoration: const InputDecoration(
        hintText: '粘贴视频链接到这里…',
        hintStyle: TextStyle(
            color: Color(0x61FFFFFF), fontSize: 14, height: 1.45),
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      onChanged: (v) => store.link = v,
    );
  }
}

class CoverThumb extends StatefulWidget {
  const CoverThumb({
    super.key,
    required this.cacheKey,
    required this.url,
    this.width = 72,
    this.height = 54,
  });
  final String cacheKey;
  final String url;
  final double width;
  final double height;

  @override
  State<CoverThumb> createState() => _CoverThumbState();
}

class _CoverThumbState extends State<CoverThumb> {
  String? path;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CoverThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey || oldWidget.url != widget.url)
      _load();
  }

  Future<void> _load() async {
    final saved = await ensureCover(widget.cacheKey, widget.url);
    if (!mounted || saved == null) return;
    setState(() => path = saved);
  }

  @override
  Widget build(BuildContext context) {
    final file = path;
    final image = file != null && File(file).existsSync()
        ? Image.file(File(file),
            width: widget.width, height: widget.height, fit: BoxFit.cover)
        : Icon(Icons.play_arrow,
            color: ink, size: widget.width < 56 ? 18 : 24);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.width < 56 ? 8 : 10),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: const Color(0xFFF2F3F5),
        alignment: Alignment.center,
        child: image,
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.sub,
      required this.badge,
      required this.badgeColor,
      this.onTap,
      this.iconBg = const Color(0xFFF2F3F5),
      this.iconColor = ink,
      this.thumb,
      this.dense = false});
  final IconData icon;
  final String title;
  final String sub;
  final String badge;
  final Color badgeColor;
  final VoidCallback? onTap;
  final Color iconBg;
  final Color iconColor;
  final Widget? thumb;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final radius = dense ? 12.0 : 18.0;
    final padV = dense ? 10.0 : 16.0;
    final padH = dense ? 12.0 : 16.0;
    final gap = dense ? 10.0 : 14.0;
    final iconSize = dense ? 36.0 : 46.0;
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 8 : 12),
      child: Material(
        color: paper,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: line)),
            child: Row(
              children: [
                thumb ??
                    Container(
                        width: iconSize,
                        height: iconSize,
                        decoration: BoxDecoration(
                            color: iconBg,
                            borderRadius:
                                BorderRadius.circular(dense ? 10 : 14)),
                        child: Icon(icon,
                            color: iconColor, size: dense ? 18 : 24)),
                SizedBox(width: gap),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: dense ? 13 : 15,
                              height: dense ? 1.2 : null)),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: ink2,
                              fontSize: dense ? 11 : 12,
                              height: dense ? 1.2 : null)),
                    ])),
                Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: dense ? 7 : 9, vertical: dense ? 2 : 4),
                  decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14)),
                  child: Text(badge,
                      style: TextStyle(
                          color: badgeColor,
                          fontSize: dense ? 10 : 11,
                          fontWeight: FontWeight.w700,
                          height: 1.1)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.store});
  final Store store;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  VideoPlayerController? controller;
  String? error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final url = widget.store.playingUrl ?? '';
    if (url.isEmpty) {
      setState(() => error = '没有播放地址');
      return;
    }
    final VideoPlayerController next;
    if (url.startsWith('http')) {
      next = VideoPlayerController.networkUrl(Uri.parse(url), httpHeaders: widget.store.playHeaders());
    } else {
      next = VideoPlayerController.file(File(url));
    }
    controller = next;
    try {
      await next.initialize();
      await next.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => error = '无法播放，请确认视频地址可访问');
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(
              title: widget.store.playingTitle ?? '播放',
              onBack: widget.store.back),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: (c != null &&
                      c.value.isInitialized &&
                      c.value.aspectRatio > 0)
                  ? c.value.aspectRatio
                  : 16 / 9,
              child: ColoredBox(
                color: Colors.black,
                child: error != null
                    ? Center(
                        child: Text(error!,
                            style: const TextStyle(color: Colors.white)))
                    : (c != null && c.value.isInitialized)
                        ? VideoPlayer(c)
                        : const Center(
                            child:
                                CircularProgressIndicator(color: Colors.white)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (c != null && c.value.isInitialized)
            Cta(
              text: c.value.isPlaying ? '暂停' : '播放',
              icon: c.value.isPlaying ? Icons.pause : Icons.play_arrow,
              onTap: () {
                c.value.isPlaying ? c.pause() : c.play();
                setState(() {});
              },
            ),
        ],
      ),
    );
  }
}

class PreviewPage extends StatefulWidget {
  const PreviewPage({super.key, required this.store});
  final Store store;

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  VideoPlayerController? _player;
  bool _loading = false;
  String? _playError;
  String _openedUrl = '';
  final PageController _albumController = PageController();
  int _albumIndex = 0;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.addListener(_onStore);
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    store.removeListener(_onStore);
    _player?.removeListener(_onPlayer);
    _player?.dispose();
    _albumController.dispose();
    super.dispose();
  }

  void _onPlayer() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleInlinePlay() async {
    final c = _player;
    if (c != null && c.value.isInitialized) {
      if (c.value.isPlaying) {
        await c.pause();
      } else {
        await c.play();
      }
      setState(() {});
      return;
    }
    await _openInline();
  }

  Future<void> _openInline({String? overrideUrl}) async {
    final url = store.resolvePlayUrl(overrideUrl: overrideUrl);
    if (url.isEmpty) {
      store.show('没有可播放的地址');
      return;
    }
    store.playingUrl = url;
    store.playingTitle = (store.parsed?['title'] ?? '播放').toString();
    if (_openedUrl == url && _player != null && _player!.value.isInitialized) {
      await _player!.play();
      setState(() {});
      return;
    }
    setState(() {
      _loading = true;
      _playError = null;
    });
    await _player?.dispose();
    _player = null;
    final VideoPlayerController next;
    if (url.startsWith('http')) {
      next = VideoPlayerController.networkUrl(Uri.parse(url),
          httpHeaders: store.playHeaders());
    } else {
      next = VideoPlayerController.file(File(url));
    }
    next.addListener(_onPlayer);
    _player = next;
    _openedUrl = url;
    try {
      await next.initialize();
      await next.play();
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _playError = '无法播放，请确认视频可访问';
        });
      }
    }
  }

  Future<void> _openLivePhoto(Map<String, dynamic> item) async {
    final url = (item['livePhotoUrl'] ??
            item['live_photo_url'] ??
            item['liveVideoUrl'] ??
            item['live_video_url'] ??
            '')
        .toString()
        .trim();
    if (url.isEmpty || !url.startsWith('http')) {
      store.show('这张图片没有实况视频');
      return;
    }
    store.playingUrl = url;
    store.playingTitle = (store.parsed?['title'] ?? '实况').toString();
    await _openInline(overrideUrl: url);
  }

  Widget _meta(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Text(k, style: const TextStyle(color: ink2, fontSize: 13)),
        const Spacer(),
        Text(v,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = store.parsed ?? {};
    final fromDownload = v['fromDownload'] == true;
    final hasLocal = store.hasLocalVideo(v);
    final imageList = asList(v['imageList']);
    final contentType = (v['contentType'] ?? '').toString();
    final videoLink = (v['downloadUrl'] ?? v['videoUrl'] ?? '').toString();
    final isLivePhoto = contentType == 'live_photo' ||
        imageList.any((item) =>
            (item['livePhotoUrl'] ?? item['live_photo_url'] ?? '')
                .toString()
                .isNotEmpty);
    // 有视频直链时按视频预览/下载；仅纯图文或实况才走相册 UI。
    final isImagePost = videoLink.isEmpty &&
        imageList.isNotEmpty &&
        (contentType == 'image_post' ||
            contentType == 'live_photo' ||
            contentType.isEmpty);
    final title = (v['title'] ?? '未命名视频').toString();
    final author = (asMap(v['author'])['nickname'] ?? '未知作者').toString();
    final source = (v['platform'] ?? '未知平台').toString();
    final cover = (v['coverUrl'] ?? '').toString();
    final link = (v['pasteText'] ?? v['sourceUrl'] ?? v['videoUrl'] ?? '')
        .toString();
    final taskId = (v['taskId'] ?? '').toString();
    final c = _player;
    final playing = c != null && c.value.isInitialized && c.value.isPlaying;
    final ready = c != null && c.value.isInitialized;

    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(
            title: fromDownload ? '下载详情' : '解析预览',
            onBack: store.back,
            actionWidget: fromDownload && !hasLocal
                ? PopupMenuButton<String>(
                    tooltip: '更多',
                    padding: EdgeInsets.zero,
                    offset: const Offset(0, 44),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    icon: const Icon(Icons.more_horiz, color: ink),
                    onSelected: (value) async {
                      if (value == 'reparse') {
                        await store.reparseCurrent();
                      } else if (value == 'normal') {
                        await store.requestDownload('normal');
                      } else if (value == 'fast') {
                        await store.requestDownload('fast');
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'reparse', child: Text('重新解析')),
                      PopupMenuItem(value: 'normal', child: Text('普通下载')),
                      PopupMenuItem(value: 'fast', child: Text('加速下载')),
                    ],
                  )
                : null,
          ),
          if (!fromDownload &&
              store.token.isNotEmpty &&
              (store.user?['vipActive'] != true) &&
              (store.user?['isVip'] != true)) ...[
            _PreviewQuotaChip(remaining: store.remainingQuota()),
            const SizedBox(height: 12),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 210,
              width: double.infinity,
              color: primary,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!isImagePost && ready)
                    ColoredBox(
                      color: Colors.black,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width:
                              c.value.size.width > 0 ? c.value.size.width : 9,
                          height: c.value.size.height > 0
                              ? c.value.size.height
                              : 16,
                          child: VideoPlayer(c),
                        ),
                      ),
                    )
                  else if (isImagePost)
                    Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          controller: _albumController,
                          itemCount: imageList.length,
                          onPageChanged: (i) =>
                              setState(() => _albumIndex = i),
                          itemBuilder: (_, index) {
                            final item = imageList[index];
                            final imageUrl = (item['url'] ??
                                    item['imageUrl'] ??
                                    item['downloadUrl'] ??
                                    item['src'] ??
                                    '')
                                .toString();
                            final hasLive = (item['livePhotoUrl'] ??
                                    item['live_photo_url'] ??
                                    '')
                                .toString()
                                .isNotEmpty;
                            return GestureDetector(
                              onTap: isLivePhoto
                                  ? () => _openLivePhoto(item)
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.network(imageUrl,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                        Icons.broken_image,
                                        color: Colors.white,
                                        size: 42),
                                  ),
                                  if (hasLive)
                                    Positioned(
                                      right: 10,
                                      top: 10,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                        child: const Row(children: [
                                          Icon(Icons.play_circle_fill,
                                              size: 13,
                                              color: Colors.white),
                                          SizedBox(width: 3),
                                          Text('实况',
                                              style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11)),
                                        ]),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                        if (imageList.length > 1)
                          Positioned(
                            bottom: 10,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(12)),
                                child: Text(
                                  '${_albumIndex + 1} / ${imageList.length}  ·  左右滑动查看',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                      ],
                    )
                  else
                    _PreviewCover(
                        cacheKey: taskId.isEmpty ? '' : 'dl_$taskId',
                        url: cover),
                  if (_loading)
                    const Center(
                        child: CircularProgressIndicator(color: Colors.white))
                  else if (_playError != null)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_playError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white)),
                      ),
                    )
                  else if (!isImagePost)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleInlinePlay,
                      child: Center(
                        child: playing
                            ? const SizedBox.expand()
                            : const CircleAvatar(
                                radius: 29,
                                backgroundColor: Colors.white,
                                child: Icon(Icons.play_arrow,
                                    color: primary, size: 32),
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  TextButton.icon(
                      onPressed: () => copyText(store, title),
                      icon: const Icon(Icons.copy, size: 14),
                      label:
                          const Text('复制标题', style: TextStyle(fontSize: 11))),
                ]),
                _meta('作者', author),
                _meta('来源', source),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () =>
                        copyText(store, '$title · 作者：$author · 来源：$source'),
                    icon: const Icon(Icons.copy, color: accent),
                    label: const Text('复制文案'))),
            const SizedBox(width: 10),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () =>
                        copyText(store, link.isEmpty ? title : link),
                    icon: const Icon(Icons.copy, color: accent),
                    label: const Text('复制链接'))),
          ]),
          const SizedBox(height: 12),
          if (isImagePost)
            Cta(
                text: isLivePhoto ? '保存图文和实况' : '保存图文图片',
                icon: Icons.download_outlined,
                color: accent,
                onTap: () => store.requestDownload('normal'))
          else if (fromDownload) ...[
            Cta(
              text: playing
                  ? '暂停'
                  : (ready
                      ? '继续播放'
                      : (hasLocal ? '播放本地视频' : '在线播放')),
              icon: playing ? Icons.pause : Icons.play_arrow,
              color: accent,
              onTap: _toggleInlinePlay,
            ),
          ] else ...[
            InfoCard(
              icon: Icons.share_outlined,
              iconBg: accentSoft,
              iconColor: accent,
              title: '推荐APP',
              sub: '可获得最高50%的收益提成，查看详情',
              badge: '详情 ›',
              badgeColor: warn,
              onTap: () => store.loggedIn
                  ? store.go('affiliate')
                  : store.openLogin(),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                  child: Cta(
                      text: '普通下载',
                      icon: Icons.download_outlined,
                      onTap: () => store.requestDownload('normal'))),
              const SizedBox(width: 12),
              Expanded(
                  child: Cta(
                      text: '加速下载',
                      color: primary,
                      icon: Icons.bolt,
                      onTap: () => store.requestDownload('fast'))),
            ]),
          ],
          const SizedBox(height: 14),
          Center(
            child: Text(
              isImagePost
                  ? (isLivePhoto ? '点击实况图片可播放短视频，也可以保存全部媒体' : '这是图文作品，可保存全部图片')
                  : (fromDownload
                      ? (hasLocal
                          ? '已下载到本地，点击封面或下方按钮直接播放'
                          : '本地未下载，点右上角可重新解析或下载')
                      : '下载时再提示开通 · 预览页不抢先推销'),
              style: const TextStyle(color: ink2, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewCover extends StatefulWidget {
  const _PreviewCover({required this.cacheKey, required this.url});
  final String cacheKey;
  final String url;

  @override
  State<_PreviewCover> createState() => _PreviewCoverState();
}

class _PreviewCoverState extends State<_PreviewCover> {
  String? path;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_PreviewCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey || oldWidget.url != widget.url) {
      path = null;
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.cacheKey.isEmpty) return;
    final saved = await ensureCover(widget.cacheKey, widget.url);
    if (!mounted || saved == null) return;
    setState(() => path = saved);
  }

  @override
  Widget build(BuildContext context) {
    final file = path;
    if (file != null && File(file).existsSync()) {
      return Image.file(File(file), fit: BoxFit.cover);
    }
    if (widget.url.startsWith('http')) {
      return Image.network(widget.url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink());
    }
    return const SizedBox.shrink();
  }
}

class _SwipeDeleteTile extends StatefulWidget {
  const _SwipeDeleteTile(
      {super.key, required this.child, required this.onDelete});
  final Widget child;
  final Future<bool> Function() onDelete;

  @override
  State<_SwipeDeleteTile> createState() => _SwipeDeleteTileState();
}

class _SwipeDeleteTileState extends State<_SwipeDeleteTile> {
  static const _actionWidth = 88.0;
  double offset = 0;
  bool busy = false;

  bool get _open => offset <= -_actionWidth / 2;

  void _snap() {
    setState(() => offset = _open ? -_actionWidth : 0);
  }

  Future<void> _delete() async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await widget.onDelete();
    if (!mounted) return;
    setState(() {
      busy = false;
      if (!ok) offset = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFFE85D5D),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: _actionWidth,
                    child: Center(
                      child: Text(busy ? '…' : '删除',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            ),
            GestureDetector(
              onHorizontalDragUpdate: (details) {
                setState(() {
                  offset = (offset + details.delta.dx).clamp(-_actionWidth, 0);
                });
              },
              onHorizontalDragEnd: (_) => _snap(),
              child: Transform.translate(
                offset: Offset(offset, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: paper,
                      border: Border.all(color: line),
                      borderRadius: BorderRadius.circular(18)),
                  child: widget.child,
                ),
              ),
            ),
            if (_open)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: _actionWidth,
                child: Material(
                  color: const Color(0xFFE85D5D),
                  child: LongPressConfirm(
                    enabled: !busy,
                    onConfirm: _delete,
                    child: Center(
                      child: Text(
                        busy ? '…' : '按住删除',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final list = store.downloads.where((item) {
      if (store.filter == 'downloading') return item['status'] != 'completed';
      if (store.filter == 'completed') return item['status'] == 'completed';
      return true;
    }).toList();
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CenterBar(title: '下载记录'),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                for (final item in [
                  ('all', '全部'),
                  ('downloading', '下载中'),
                  ('completed', '已完成')
                ])
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        store.filter = item.$1;
                        store.refresh();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                            color: store.filter == item.$1
                                ? paper
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11)),
                        alignment: Alignment.center,
                        child: Text(item.$2,
                            style: TextStyle(
                                fontWeight: store.filter == item.$1
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color:
                                    store.filter == item.$1 ? primary : ink2)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (store.downloading)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: paper,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: line)),
              child: Row(
                children: [
                  CoverThumb(
                      cacheKey: store.downloadCoverKey,
                      url: store.downloadCoverUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            store.downloadHint.isEmpty
                                ? '正在下载'
                                : store.downloadHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text(
                            '下载中 ${(store.downloadProgress * 100).clamp(0, 100).toStringAsFixed(0)}%',
                            style:
                                const TextStyle(color: accent, fontSize: 12)),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                            value: store.downloadProgress.clamp(0, 1),
                            color: accent,
                            backgroundColor: bg,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(6)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (list.isEmpty && !store.downloading)
            const Center(child: Text('暂无记录', style: TextStyle(color: ink2))),
          for (final item in list)
            _SwipeDeleteTile(
              key: ValueKey('dl_${item['id']}'),
              onDelete: () => store.deleteDownload(item),
              child: item['status'] != 'completed'
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(children: [
                            CoverThumb(
                                cacheKey: 'dl_${item['id']}',
                                url: (item['coverUrl'] ?? '').toString()),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text((item['title'] ?? '未命名').toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700))),
                            Text('${item['progress'] ?? 0}%',
                                style: const TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w700)),
                          ]),
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                              value: ((item['progress'] as num?) ?? 0) / 100,
                              color: accent,
                              backgroundColor: bg,
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(6)),
                        ],
                      ),
                    )
                  : Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => store.openDownloadItem(item),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              CoverThumb(
                                  cacheKey: 'dl_${item['id']}',
                                  url: (item['coverUrl'] ?? '').toString()),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text((item['title'] ?? '未命名').toString(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15)),
                                    Text('${item['platform'] ?? '视频'} · 已保存到相册',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: ink2, fontSize: 12)),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                    color: accent.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(16)),
                                child: const Text('播放',
                                    style: TextStyle(
                                        color: accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}


class _QrImage extends StatelessWidget {
  const _QrImage({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    if (!url.startsWith('http')) {
      return Container(
        width: 140,
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: line, width: 2)),
        child: const Text('微信二维码', style: TextStyle(color: ink2, fontSize: 12)),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.network(
        url,
        width: 140,
        height: 140,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Container(
          width: 140,
          height: 140,
          alignment: Alignment.center,
          color: bg,
          child: const Text('二维码加载失败',
              style: TextStyle(color: ink2, fontSize: 12)),
        ),
      ),
    );
  }
}

bool _isHttpUrl(String value) => value.trim().startsWith('http');

String _contactQrUrl(Store store) {
  final qr = store.t('contact.qrcode', '').trim();
  if (_isHttpUrl(qr)) return qr;
  final tip = store.t('contact.qrcode_tip', '').trim();
  if (_isHttpUrl(tip)) return tip;
  return '';
}

String _contactQrTip(Store store) {
  final tip = store.t('contact.qrcode_tip', '').trim();
  if (tip.isEmpty || _isHttpUrl(tip)) return '扫码添加客服微信';
  return tip;
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final u = store.user ?? {};
    final phoneRaw = (u['phone'] ?? '').toString();
    final phone = phoneRaw.isEmpty ? '未登录' : maskPhone(phoneRaw);
    final version = store.appVersionShort;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: '设置', onBack: store.back),
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 2, 8, 8),
            child: Text('账号配置',
                style: TextStyle(fontSize: 12, color: Color(0xFF9AA3AD))),
          ),
          _settingsGroup([
            _settingsRow('手机号', phone, null),
            _settingsRow(
              '绑定邮箱',
              store.loggedIn
                  ? (store.boundEmail.isEmpty
                      ? '未绑定'
                      : maskEmail(store.boundEmail))
                  : '登录后绑定',
              () {
                if (!store.loggedIn) {
                  store.openLogin();
                  return;
                }
                store.openBindEmail();
              },
            ),
            _settingsRow(
              '登录密码',
              store.loggedIn
                  ? (store.hasPassword ? '已设置' : '未设置')
                  : '登录后设置',
              () {
                if (!store.loggedIn) {
                  store.openLogin();
                  return;
                }
                store.openSetPassword();
              },
            ),
          ]),
          _settingsGroup([
            _settingsRow('隐私保护指引', '',
                () => store.openDoc('legal.privacy', '隐私保护指引')),
            _settingsRow('用户服务协议', '',
                () => store.openDoc('legal.agreement', '用户服务协议')),
          ]),
          _settingsGroup([
            TapConfirmSettingsAction(
              label: '清除缓存',
              message: '将清除本地缓存，不会退出登录。确定清除吗？',
              confirmText: '清除',
              onConfirm: () async {
                await store.clearCache();
              },
            ),
            _settingsRow(
                '消息通知', '', () => store.openSystemNotificationSettings()),
          ]),
          _settingsGroup([
            _settingsVersionRow(store, version),
            _settingsRow('应用名称', '极速喵', null),
          ]),
          if (store.loggedIn) ...[
            const SizedBox(height: 8),
            _settingsGroup([
              TapConfirmSettingsAction(
                label: '退出登录',
                message: '确定退出当前账号吗？',
                confirmText: '退出',
                danger: true,
                onConfirm: () async {
                  await store.logout();
                },
              ),
            ]),
          ],
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 22, 8, 8),
            child: Center(
              child: Text(
                '短视频去水印提取工具，粘贴分享链接即可解析下载',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12, color: Color(0xFF9AA3AD), height: 1.7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsGroup(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: line)),
      child: Column(children: children),
    );
  }

  Widget _settingsRow(String title, String value, VoidCallback? onTap) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        children: [
          Expanded(
              child: Text(title, style: const TextStyle(fontSize: 14))),
          if (value.isNotEmpty)
            Text(value, style: const TextStyle(color: ink2, fontSize: 13)),
          if (onTap != null) ...[
            if (value.isNotEmpty) const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: Color(0xFFC0C6CF), size: 20),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      child: row,
    );
  }

  Widget _settingsVersionRow(Store store, String version) {
    final has = store.hasAvailableUpdate;
    return InkWell(
      onTap: () {
        if (has) {
          store.openAvailableUpdate();
        } else {
          store.checkAppUpdate(manual: true);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            const Text('当前版本', style: TextStyle(fontSize: 14)),
            if (has) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '有更新',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.2),
                ),
              ),
            ],
            const Spacer(),
            Text(
              version,
              style: TextStyle(
                color: has ? warn : ink2,
                fontSize: 13,
                fontWeight: has ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: Color(0xFFC0C6CF), size: 20),
          ],
        ),
      ),
    );
  }
}

class _HomeUpdateBanner extends StatelessWidget {
  const _HomeUpdateBanner({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final info = store.availableUpdate;
    final name = info?.versionName ?? '';
    final force = store.updateForce;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: store.openAvailableUpdate,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8F0),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFF3D9B8)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: warnSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.system_update_alt_rounded,
                      size: 16, color: warn),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        force
                            ? '须更新到 $name'
                            : '发现新版本 $name',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '当前 ${store.appVersionShort} · 点此查看更新说明',
                        style: const TextStyle(fontSize: 11, color: ink2),
                      ),
                    ],
                  ),
                ),
                const Text(
                  '更新',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: warn),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RedeemPage extends StatelessWidget {
  const RedeemPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: '卡密兑换', onBack: store.back),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              '输入卡密可延长会员天数。每张卡密仅可使用一次。',
              style: TextStyle(fontSize: 12, color: ink2, height: 1.7),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Field(
                  label: '卡密',
                  value: store.redeemCode,
                  hint: '请输入卡密',
                  onChanged: (v) => store.redeemCode = v,
                ),
                MorphCta(
                  text: '立即兑换',
                  color: accent,
                  busy: store.busy,
                  onTap: store.busy ? () {} : store.redeemVip,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SetPasswordPage extends StatelessWidget {
  const SetPasswordPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final raw = (store.user?['phone'] ?? store.phone).toString();
    final masked = raw.isEmpty ? '' : maskPhone(raw);
    final title = store.hasPassword ? '修改密码' : '设置密码';
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: title, onBack: store.back),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              '设置后可用手机号 + 密码登录。未设置密码的账号，也可在此完成首次设置。',
              style: TextStyle(fontSize: 12, color: ink2, height: 1.7),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('当前手机号',
                    style: TextStyle(color: ink2, fontSize: 13)),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: line, width: 1.5),
                  ),
                  child: Text(
                    masked.isEmpty ? '—' : masked,
                    style: const TextStyle(fontSize: 14, color: ink2),
                  ),
                ),
                const SizedBox(height: 12),
                Field(
                  label: '验证码',
                  value: store.code,
                  hint: '请输入验证码',
                  onChanged: (v) => store.code = v,
                  suffix: _SetPwdCodeButton(store: store),
                ),
                Field(
                  label: '新密码',
                  value: store.password,
                  hint: '至少 6 位',
                  obscureText: true,
                  onChanged: (v) => store.password = v,
                ),
                Field(
                  label: '确认密码',
                  value: store.password2,
                  hint: '再次输入密码',
                  obscureText: true,
                  onChanged: (v) => store.password2 = v,
                ),
                MorphCta(
                  text: '确认设置',
                  color: accent,
                  busy: store.busy,
                  onTap: store.busy ? () {} : store.setPasswordFromSettings,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetPwdCodeButton extends StatelessWidget {
  const _SetPwdCodeButton({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final cooling = store.codeLeft > 0;
    final sending = store.codeSending;
    final enabled = !cooling && !sending;
    final label =
        cooling ? '${store.codeLeft}s' : (sending ? '发送中…' : '获取验证码');
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: TextButton(
        onPressed: enabled ? store.sendCodeForSetPassword : null,
        style: TextButton.styleFrom(
          foregroundColor: accent,
          disabledForegroundColor: ink2,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class BindEmailPage extends StatelessWidget {
  const BindEmailPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final bound = store.boundEmail;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(
              title: bound.isEmpty ? '绑定邮箱' : '更换邮箱', onBack: store.back),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              '绑定后可用邮箱登录，也可在忘记密码时用邮箱收取验证码重置密码。',
              style: TextStyle(fontSize: 12, color: ink2, height: 1.7),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (bound.isNotEmpty) ...[
                  const Text('当前邮箱',
                      style: TextStyle(color: ink2, fontSize: 13)),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: line, width: 1.5),
                    ),
                    child: Text(maskEmail(bound),
                        style: const TextStyle(fontSize: 14, color: ink2)),
                  ),
                  const SizedBox(height: 12),
                ],
                Field(
                  label: '邮箱',
                  value: store.phone,
                  hint: '请输入邮箱',
                  onChanged: (v) => store.phone = v,
                ),
                Field(
                  label: '验证码',
                  value: store.code,
                  hint: '请输入邮箱验证码',
                  onChanged: (v) => store.code = v,
                  suffix: _BindEmailCodeButton(store: store),
                ),
                MorphCta(
                  text: '确认绑定',
                  color: accent,
                  busy: store.busy,
                  onTap: store.busy ? () {} : store.bindEmail,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BindEmailCodeButton extends StatelessWidget {
  const _BindEmailCodeButton({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final cooling = store.codeLeft > 0;
    final sending = store.codeSending;
    final enabled = !cooling && !sending;
    final label =
        cooling ? '${store.codeLeft}s' : (sending ? '发送中…' : '获取验证码');
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: TextButton(
        onPressed: enabled ? store.sendBindEmailCode : null,
        style: TextButton.styleFrom(
          foregroundColor: accent,
          disabledForegroundColor: ink2,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class TasksPage extends StatelessWidget {
  const TasksPage({super.key, required this.store});
  final Store store;

  static const _inviteNeed = 5;

  @override
  Widget build(BuildContext context) {
    final u = store.user ?? {};
    final vip = u['vipActive'] == true || u['isVip'] == true;
    final inviteCount = store.inviteeCount.clamp(0, 9999);
    final inviteDone = store.inviteRewardClaimed;
    final inviteOn = store.inviteTaskEnabled;
    final inviteReady = inviteOn && !inviteDone && inviteCount >= _inviteNeed;
    final freeOn = store.freeVipEnabled;
    final freeDone = store.freeVipClaimed;
    final adOn = store.adTaskEnabled;
    final expire = _memberExpire(u['vipExpireAt']);
    final prog = (inviteCount / _inviteNeed).clamp(0.0, 1.0);

    String adBtn;
    VoidCallback? adTap;
    var adGhost = false;
    if (vip) {
      adBtn = '会员免广告';
      adGhost = true;
    } else if (!adOn) {
      adBtn = '未开放';
      adGhost = true;
    } else {
      adBtn = '领取';
      adTap = store.openMpWatchAd;
    }

    String inviteBtn;
    VoidCallback? inviteTap;
    var inviteGhost = false;
    var inviteDoneStyle = false;
    if (!inviteOn) {
      inviteBtn = '未开放';
      inviteGhost = true;
    } else if (inviteDone) {
      inviteBtn = '已领取';
      inviteDoneStyle = true;
    } else if (inviteReady) {
      inviteBtn = '领取';
      inviteTap = store.claimInviteVip;
    } else {
      inviteBtn = '去邀请';
      inviteTap = () => store.go('affiliate');
    }

    String freeBtn;
    VoidCallback? freeTap;
    var freeGhost = false;
    var freeDoneStyle = false;
    if (freeDone) {
      freeBtn = '已领取';
      freeDoneStyle = true;
    } else if (!freeOn) {
      freeBtn = '未开放';
      freeGhost = true;
    } else {
      freeBtn = '领取';
      freeTap = store.claimFreeVip;
    }

    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CenterBar(title: '任务中心', onBack: store.back),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2F2F2F), Color(0xFF1C1C1C), Color(0xFF171717)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('做任务领福利',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('完成任务可领解析次数或体验会员',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.72),
                        fontSize: 13,
                        height: 1.55)),
                const SizedBox(height: 12),
                Text(vip ? '当前：会员' : '当前：普通用户',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.92), fontSize: 12)),
                if (vip) ...[
                  const SizedBox(height: 2),
                  Text('到期：$expire',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.72), fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(2, 10, 2, 4),
                  child: Text('每日 / 成长任务',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                ),
                _taskRow(
                  icon: Icons.bolt,
                  iconBg: accentSoft,
                  iconColor: accent,
                  name: '看广告 +1 次',
                  desc: vip
                      ? '会员不限次数，无需看广告'
                      : (adOn ? '看完即到账，不限次数，愿看即可' : '活动未开启'),
                  tag: (!vip && adOn) ? '微信小程序' : null,
                  btn: adBtn,
                  ghost: adGhost,
                  onTap: adTap,
                ),
                _taskRow(
                  icon: Icons.share_outlined,
                  iconBg: warnSoft,
                  iconColor: warn,
                  name: '邀请 5 位好友',
                  desc: !inviteOn
                      ? '活动未开启'
                      : (inviteDone
                          ? '已领取 1 日会员'
                          : '邀请注册满 5 人，领 1 日会员 · $inviteCount/$_inviteNeed'),
                  progress: inviteOn ? (inviteDone ? 1 : prog) : null,
                  btn: inviteBtn,
                  ghost: inviteGhost,
                  done: inviteDoneStyle,
                  onTap: inviteTap,
                ),
                _taskRow(
                  icon: Icons.workspace_premium_outlined,
                  iconBg: const Color(0xFFF0F1F3),
                  iconColor: ink,
                  name: '免费领 7 天会员',
                  desc: freeDone
                      ? '已领取，每账号一次'
                      : (freeOn ? '活动限领一次' : '活动未开启'),
                  btn: freeBtn,
                  ghost: freeGhost,
                  done: freeDoneStyle,
                  onTap: freeTap,
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: line),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('说明',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                SizedBox(height: 8),
                Text('1. 广告在微信小程序内播放；完整看完才到账，不限次数，可反复领取',
                    style: TextStyle(fontSize: 12, color: ink2, height: 1.7)),
                Text('2. 邀请：好友用你的邀请码成功注册即计入，满 5 人可领 1 日会员（每账号一次）',
                    style: TextStyle(fontSize: 12, color: ink2, height: 1.7)),
                Text('3. 免费 7 天会员由活动开关控制；非会员每日自动补给 1 次解析',
                    style: TextStyle(fontSize: 12, color: ink2, height: 1.7)),
                Text('4. 需要更多次数可开通会员',
                    style: TextStyle(fontSize: 12, color: ink2, height: 1.7)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => store.go('vip'),
            child: const Text('去开通会员 ›',
                style: TextStyle(
                    color: accent, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _taskRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String name,
    required String desc,
    String? tag,
    double? progress,
    required String btn,
    VoidCallback? onTap,
    bool ghost = false,
    bool done = false,
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: line)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, height: 1.3)),
                const SizedBox(height: 4),
                Text(desc,
                    style: const TextStyle(
                        fontSize: 12, color: ink2, height: 1.45)),
                if (progress != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: const Color(0xFFEEF0F3),
                      color: accent,
                    ),
                  ),
                ],
                if (tag != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: accentSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(tag,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accent)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          _taskBtn(btn, onTap: onTap, ghost: ghost, done: done),
        ],
      ),
    );
  }

  Widget _taskBtn(String label,
      {VoidCallback? onTap, bool ghost = false, bool done = false}) {
    final enabled = onTap != null;
    Color bgColor;
    Color fgColor;
    if (done) {
      bgColor = accentSoft;
      fgColor = const Color(0xFF2A7A40);
    } else if (ghost || !enabled) {
      bgColor = const Color(0xFFF3F4F6);
      fgColor = ink2;
    } else {
      bgColor = accent;
      fgColor = Colors.white;
    }
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      elevation: (!ghost && !done && enabled) ? 2 : 0,
      shadowColor: accent.withOpacity(0.35),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minWidth: 76),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          child: Text(label,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: fgColor)),
        ),
      ),
    );
  }
}

class MePage extends StatelessWidget {
  const MePage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final u = store.user ?? {};
    final vip = u['vipActive'] == true;
    final nick = (u['nickname'] ?? u['nickName'] ?? '').toString().trim();
    final phoneRaw = (u['phone'] ?? '').toString().trim();
    final phoneLabel = phoneRaw.isEmpty ? '' : maskPhone(phoneRaw);
    return PageScroll(
      child: Column(
        children: [
          CenterBar(
            title: '我的',
            actionWidget: IconBtn(
              icon: Icons.settings_outlined,
              onTap: store.openSettings,
            ),
          ),
          Material(
            color: paper,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: store.loggedIn ? null : store.openLogin,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: line)),
                child: Row(
                  children: [
                    const ClipOval(
                      child: PandaMark(size: 56, rounded: false),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            store.loggedIn
                                ? (nick.isEmpty ? '熊猫用户' : nick)
                                : '点击登录 / 注册',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                height: 1.25),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            store.loggedIn
                                ? (phoneLabel.isEmpty ? '已登录' : phoneLabel)
                                : '登录后可解析下载与分销',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: ink2, fontSize: 12, height: 1.25),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        if (!store.loggedIn) {
                          store.openLogin();
                        } else if (vip) {
                          store.go('member');
                        } else {
                          store.go('vip');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: warnSoft,
                            borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.workspace_premium,
                              size: 14,
                              color: warn,
                            ),
                            const SizedBox(width: 3),
                            Text(vip ? '会员' : '开通 VIP',
                                style: const TextStyle(
                                    color: warn,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _group([
            _row(Icons.bolt, '加速下载', 'VIP 专享',
                () => store.loggedIn ? store.go('vip') : store.openLogin()),
            _row(
                Icons.card_giftcard_outlined,
                '任务中心',
                store.tasksCenterEnabled ? '领次数 / 会员' : '未开放',
                () =>
                    store.loggedIn ? store.go('tasks') : store.openLogin()),
            _row(
                Icons.share_outlined,
                '推广赚钱',
                '分销赚佣金',
                () =>
                    store.loggedIn ? store.go('affiliate') : store.openLogin()),
          ]),
          _group([
            _row(Icons.language, '官方网站', '', store.openWebsite),
            _row(
                Icons.chat_bubble_outline,
                '意见反馈',
                '',
                () =>
                    store.loggedIn ? store.go('feedback') : store.openLogin()),
            _row(Icons.settings_outlined, '设置', '', store.openSettings),
          ]),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              children: [
                const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('联系我们',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15))),
                _contact(store, '客服微信',
                    store.t('contact.wechat', 'jisuxiongmao_kefu')),
                _contact(store, 'QQ 邮箱',
                    store.t('contact.email', '123456789@qq.com')),
                const SizedBox(height: 12),
                _QrImage(url: _contactQrUrl(store)),
                const SizedBox(height: 8),
                Text(_contactQrTip(store),
                    style: const TextStyle(color: ink2, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: line)),
      child: Column(children: children),
    );
  }

  Widget _row(IconData icon, String title, String value, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: ink),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (value.isNotEmpty)
          Text(value, style: const TextStyle(color: ink2, fontSize: 13)),
        const Icon(Icons.chevron_right, color: Color(0xFFC0C6CF)),
      ]),
      onTap: onTap,
    );
  }

  Widget _contact(Store store, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        Text(label, style: const TextStyle(color: ink2, fontSize: 13)),
        const SizedBox(width: 8),
        Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13))),
        TextButton(
            onPressed: () => copyText(store, value), child: const Text('复制')),
      ]),
    );
  }
}

String _virtualPaidCount() {
  const start = 12860;
  final days = DateTime.now().difference(DateTime(2026, 1, 1)).inDays;
  final count = start + (days < 0 ? 0 : days) * 17;
  final text = count.toString();
  final buf = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buf.write(',');
    buf.write(text[i]);
  }
  return buf.toString();
}

String _memberExpire(dynamic raw) {
  final text = (raw ?? '').toString();
  if (text.isEmpty) return '长期有效';
  final time = DateTime.tryParse(text)?.toLocal();
  if (time == null) return text.split('T').first;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
}

class MemberPage extends StatelessWidget {
  const MemberPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final u = store.user ?? {};
    final vip = u['vipActive'] == true;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: '会员信息', onBack: store.back),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                  colors: [Color(0xFF2B2B2B), Color(0xFF1C1C1C)]),
            ),
            child: Column(
              children: [
                const CircleAvatar(
                    radius: 28,
                    backgroundColor: Color(0x33F2994A),
                    child: Icon(Icons.workspace_premium, color: warn)),
                const SizedBox(height: 12),
                Text(vip ? '当前是会员' : '当前未开通',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(vip ? '会员权益已生效' : '开通后可查看到期时间',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.7), fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              children: [
                _line('会员状态', vip ? '会员' : '未开通'),
                _line('到期时间', vip ? _memberExpire(u['vipExpireAt']) : '—'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: ink2, fontSize: 14)),
          const Spacer(),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ],
      ),
    );
  }
}

class VipPage extends StatelessWidget {
  const VipPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final plans = store.plans;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(
              title: '开通会员',
              onBack: store.back,
              action: Icons.more_horiz,
              onAction: () => store.show('更多操作')),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                    colors: [Color(0xFF2B2B2B), Color(0xFF1C1C1C)])),
            child: Column(
              children: [
                const CircleAvatar(
                    radius: 28,
                    backgroundColor: Color(0x33F2994A),
                    child: Icon(Icons.workspace_premium, color: warn)),
                const SizedBox(height: 12),
                Text(store.planVipTitle(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(store.t('plan.subtitle', '无限解析 · 免广告 · App 可加速'),
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.7), fontSize: 13)),
                const SizedBox(height: 10),
                Text('已有 ${_virtualPaidCount()} 人支付',
                    style: const TextStyle(
                        color: warn,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Row(children: [
            Expanded(child: _Perk(title: '无限解析', sub: '不限次数')),
            SizedBox(width: 10),
            Expanded(child: _Perk(title: '免广告', sub: '下载不用看广告')),
            SizedBox(width: 10),
            Expanded(child: _Perk(title: '多线程加速', sub: 'App 专享')),
          ]),
          const Padding(
              padding: EdgeInsets.only(top: 18, bottom: 12),
              child: Text('选择套餐',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          if (plans.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text('暂无可购套餐，请稍后再试',
                  style: TextStyle(color: ink2, fontSize: 13)),
            ),
          for (final plan in plans) _plan(store, plan),
          Cta(
              text: store.busy ? '请稍候…' : '立即开通',
              color: warn,
              onTap: store.busy || plans.isEmpty ? () {} : store.pay),
          const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(
                  child: Text('开通即同意会员服务协议 · 虚拟商品不支持退款',
                      style: TextStyle(color: ink2, fontSize: 11)))),
          const SizedBox(height: 12),
          InfoCard(
              icon: Icons.vpn_key_outlined,
              iconBg: warnSoft,
              iconColor: warn,
              title: '卡密兑换',
              sub: '已有卡密？点这里兑换会员天数',
              badge: '兑换 ›',
              badgeColor: accent,
              onTap: store.openRedeem),
          const SizedBox(height: 12),
          InfoCard(
              icon: Icons.share_outlined,
              iconBg: accentSoft,
              iconColor: accent,
              title: '推广赚钱',
              sub: store.t('affiliate.entry', '邀请好友开通会员，最高得 50% 佣金'),
              badge: '分销 ›',
              badgeColor: warn,
              onTap: () => store.go('affiliate')),
        ],
      ),
    );
  }

  Widget _plan(Store store, Map<String, dynamic> plan) {
    final type = (plan['type'] ?? '').toString();
    final on = store.selectedPlan == type;
    final amount = plan['amount'];
    final price = amount is num
        ? (amount % 1 == 0 ? '¥${amount.toInt()}' : '¥$amount')
        : '¥$amount';
    final days = int.tryParse('${plan['days'] ?? 0}') ?? 0;
    final months = int.tryParse('${plan['months'] ?? 0}') ?? 0;
    final quota = int.tryParse('${plan['quota'] ?? 0}') ?? 0;
    final kind = (plan['kind'] ?? '').toString();
    var desc = (plan['desc'] ?? '').toString().trim();
    if (desc.isEmpty) {
      if (kind == 'quota' || quota > 0) {
        desc = months > 0
            ? '加 $quota 次 · 有效期 $months 个月'
            : days > 0
                ? '加 $quota 次 · 有效期 $days 天'
                : '加 $quota 次解析/下载';
      } else if (months > 0) {
        desc = '$months 个月会员';
      } else if (days > 0) {
        desc = '$days 天会员';
      }
    }
    return GestureDetector(
      onTap: () {
        store.selectedPlan = type;
        store.refresh();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: on ? const Color(0xFFFFFDF9) : paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? warn : line, width: 2),
        ),
        child: Row(
          children: [
            Icon(on ? Icons.radio_button_checked : Icons.radio_button_off,
                color: on ? warn : const Color(0xFFC0C6CF)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(
                      '${plan['name'] ?? planName(type)}${type == 'year' ? '  最划算' : ''}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(desc, style: const TextStyle(color: ink2, fontSize: 12)),
                ])),
            Text(price,
                style: const TextStyle(
                    color: warn, fontWeight: FontWeight.w800, fontSize: 18)),
          ],
        ),
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  const _Perk({required this.title, required this.sub});
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
          color: paper,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: line)),
      child: Column(children: [
        const Icon(Icons.bolt, color: accent, size: 22),
        const SizedBox(height: 6),
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        Text(sub, style: const TextStyle(color: ink2, fontSize: 11)),
      ]),
    );
  }
}

class AffiliatePage extends StatelessWidget {
  const AffiliatePage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final u = store.user ?? {};
    final a = {
      ...u,
      ...?store.affiliate,
    };
    final inviteCode = (a['inviteCode'] ?? '').toString();
    final inviteLink = (a['inviteLink'] ?? '').toString();
    final shareText = (a['shareText'] ?? '').toString().isNotEmpty
        ? (a['shareText'] ?? '').toString()
        : (inviteLink.isNotEmpty
            ? '「极速喵」下载神器，用我的邀请码 $inviteCode 开通会员 👉 $inviteLink'
            : '');
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(
              title: '分销中心',
              onBack: store.back,
              action: Icons.more_horiz,
              onAction: () => store.show('分销规则见下方')),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                    colors: [Color(0xFF2B2B2B), Color(0xFF1C1C1C)])),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('推广极速喵，轻松赚佣金',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('好友通过你的邀请码开通会员，你即可获得收益',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.7), fontSize: 13)),
                const SizedBox(height: 16),
                Row(children: [
                  _stat(money((a['totalCommission'] as num?) ?? 0), '累计佣金'),
                  _stat(
                      money((a['balance'] as num?) ??
                          (a['commissionBalance'] as num?) ??
                          0),
                      '可提现余额'),
                  _stat('${a['inviteeCount'] ?? store.invitees.length}', '已邀请'),
                  _stat('${a['openedCount'] ?? 0}', '已开通'),
                ]),
              ],
            ),
          ),
          const Padding(
              padding: EdgeInsets.only(top: 20, bottom: 12),
              child: Text('我的邀请',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('我的邀请码',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: bg, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Expanded(
                        child: Text(inviteCode.isEmpty ? '加载中…' : inviteCode,
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2))),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed: inviteCode.isEmpty
                          ? null
                          : () => copyText(store, inviteCode),
                      child: const Text('复制'),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                Cta(
                  text: '复制推广链接',
                  color: primary,
                  icon: Icons.share_outlined,
                  onTap: () {
                    final text = shareText.isNotEmpty ? shareText : inviteLink;
                    if (text.isEmpty) {
                      store.show('邀请信息加载中，请稍后再试');
                      return;
                    }
                    copyText(store, text);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(
                      child: Text('推广明细',
                          style: TextStyle(fontWeight: FontWeight.w700))),
                  if (store.promotionTotal > 20 ||
                      store.promotions.length >= 20)
                    TextButton(
                      onPressed: () => store.go('affiliate_promotions'),
                      child: const Text('查看更多 ›',
                          style: TextStyle(color: accent, fontSize: 12)),
                    ),
                ]),
                if (store.promotions.isEmpty)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                          child:
                              Text('还没有推广记录', style: TextStyle(color: ink2))))
                else ...[
                  const SizedBox(height: 4),
                  const PromotionTableHeader(),
                  for (final item in store.promotions.take(20))
                    PromotionTableRow(store: store, item: item),
                  if (store.promotionTotal > 20) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => store.go('affiliate_promotions'),
                        child: Text('查看全部 ${store.promotionTotal} 条 ›',
                            style: const TextStyle(color: accent)),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Cta(
              text: '申请提现',
              color: warn,
              icon: Icons.account_balance_wallet_outlined,
              onTap: () {
                store.showWithdraw = true;
                store.refresh();
              }),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('分销规则',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Text('· ${store.t('affiliate.example', '受邀人开通会员后按比例返佣')}',
                    style: const TextStyle(color: ink2, height: 1.7)),
                Text(
                    '· 普通用户 ${store.t('affiliate.rate.normal', '20')}%，会员 ${store.t('affiliate.rate.member', '30')}%，流量主最高 ${store.t('affiliate.rate.traffic', '50')}%',
                    style: const TextStyle(color: ink2, height: 1.7)),
                Text(
                    '· 满 ${store.t('affiliate.withdraw.min', '10')} 元可提现，${store.t('affiliate.withdraw.eta', '通常 12 小时内到账')}',
                    style: const TextStyle(color: ink2, height: 1.7)),
                Text('· ${store.t('affiliate.anti_cheat', '自推小号可能被认定作弊，不予结算')}',
                    style: const TextStyle(color: ink2, height: 1.7)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String num, String label) {
    return Expanded(
        child: Column(children: [
      Text(num,
          style: const TextStyle(
              color: warn, fontWeight: FontWeight.w800, fontSize: 14)),
      Text(label,
          style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 10)),
    ]));
  }
}

class PromotionListPage extends StatelessWidget {
  const PromotionListPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final list =
        store.promotionsAll.isNotEmpty ? store.promotionsAll : store.promotions;
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: '推广明细', onBack: store.back),
          Text('共 ${store.promotionTotal} 条',
              style: const TextStyle(color: ink2, fontSize: 12)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (list.isEmpty)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                          child:
                              Text('还没有推广记录', style: TextStyle(color: ink2))))
                else ...[
                  const PromotionTableHeader(),
                  for (final item in list)
                    PromotionTableRow(store: store, item: item),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PromotionTableHeader extends StatelessWidget {
  const PromotionTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Expanded(
            flex: 5,
            child: Text('好友',
                style: TextStyle(
                    color: ink2, fontSize: 11, fontWeight: FontWeight.w600))),
        Expanded(
            flex: 2,
            child: Text('开通',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: ink2, fontSize: 11, fontWeight: FontWeight.w600))),
        Expanded(
            flex: 2,
            child: Text('比例',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: ink2, fontSize: 11, fontWeight: FontWeight.w600))),
        Expanded(
            flex: 3,
            child: Text('佣金',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: ink2, fontSize: 11, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

class PromotionTableRow extends StatelessWidget {
  const PromotionTableRow({super.key, required this.store, required this.item});
  final Store store;
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final vip = item['vipActive'] == true;
    final phone = maskPhone((item['phone'] ?? '').toString());
    final name = (item['nickname'] ?? '用户 $phone').toString();
    final rate = (item['ratePercent'] as num?)?.round() ??
        (((store.affiliate?['ratePercent'] as num?) ?? 20).round());
    final commission = (item['commission'] as num?) ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                Text(phone, style: const TextStyle(color: ink2, fontSize: 11)),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              vip ? '是' : '否',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: vip ? accent : ink2,
                  fontSize: 13,
                  fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text('$rate%',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            flex: 3,
            child: Text(
              money(commission),
              textAlign: TextAlign.right,
              style: TextStyle(
                  color: vip ? warn : ink2,
                  fontSize: 13,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class WithdrawSheet extends StatelessWidget {
  const WithdrawSheet({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final acc = store.account;
    final wechatQr =
        store.payChannel == 'wechat' && store.payAccount.startsWith('http');
    return Container(
      color: paper,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: const Color(0xFFE0E3E8),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Text('申请提现',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: '关闭',
                      onPressed: () {
                        store.showWithdraw = false;
                        store.refresh();
                      },
                      icon: const Icon(Icons.close, color: ink2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (acc == null) ...[
              Text(store.t('common.withdraw_lock_tip', '设置完成后将无法修改'),
                  style: const TextStyle(color: warn, fontSize: 12)),
              const SizedBox(height: 12),
              _pay('支付宝', store.payChannel == 'alipay', () => _set('alipay')),
              _pay('微信', store.payChannel == 'wechat', () => _set('wechat')),
              if (store.payChannel == 'alipay')
                Field(
                    label: '支付宝账号',
                    value: store.payAccount,
                    hint: '保存后不能修改',
                    onChanged: (v) => store.payAccount = v)
              else ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('微信收款二维码',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: store.pickWithdrawQr,
                  child: Container(
                    width: double.infinity,
                    height: 140,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: wechatQr
                        ? Image.network(store.payAccount, fit: BoxFit.contain)
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.qr_code_2, color: ink2, size: 36),
                              SizedBox(height: 8),
                              Text('点击上传收款码图片',
                                  style: TextStyle(color: ink2, fontSize: 13)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('请上传微信「收款二维码」截图，不是微信号',
                      style: TextStyle(color: ink2, fontSize: 11)),
                ),
              ],
              const SizedBox(height: 12),
              Cta(text: '确认配置', color: accent, onTap: store.saveAccount),
              TextButton(
                onPressed: () {
                  store.showWithdraw = false;
                  store.refresh();
                },
                child: const Text('关闭'),
              ),
            ] else ...[
              if (acc['channel'] == 'wechat') ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('微信收款码',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 8),
                if ((acc['account'] ?? '').toString().startsWith('http'))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(acc['account'].toString(),
                        height: 120, fit: BoxFit.contain),
                  )
                else
                  Text('${acc['account']}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
              ] else
                Text('支付宝  ${acc['account']}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Field(
                  label: '提现金额',
                  value: store.withdrawAmount,
                  hint: '满 10 元可提',
                  onChanged: (v) => store.withdrawAmount = v),
              Text('可提现余额：${money((store.affiliate?['balance'] as num?) ?? 0)}',
                  style: const TextStyle(color: warn, fontSize: 11)),
              const SizedBox(height: 12),
              Cta(text: '确认提现', color: accent, onTap: store.withdraw),
              TextButton(
                onPressed: () {
                  store.showWithdraw = false;
                  store.refresh();
                },
                child: const Text('取消'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _set(String channel) {
    store.payChannel = channel;
    store.payAccount = '';
    store.refresh();
  }

  Widget _pay(String title, bool on, VoidCallback tap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: on ? accent : line, width: 1.5)),
        tileColor: on ? accentSoft : paper,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: Icon(on ? Icons.radio_button_checked : Icons.radio_button_off,
            color: on ? accent : const Color(0xFFC0C6CF)),
        onTap: tap,
      ),
    );
  }
}

class FeedbackPage extends StatelessWidget {
  const FeedbackPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final types =
        store.t('feedback.types', '功能新增,问题反馈,优化建议').split(RegExp(r'[,，]'));
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: '意见反馈', onBack: store.back),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                    colors: [Color(0xFF2B2B2B), Color(0xFF1C1C1C)])),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(store.t('feedback.guide_title', '做用户有用的短视频下载工具'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
                const SizedBox(height: 8),
                Text(store.t('feedback.guide_body', '使用中的问题、建议都可以告诉我们'),
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.75), fontSize: 13)),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: warn.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(store.t('feedback.slogan', '听人劝，吃饱饭'),
                      style: const TextStyle(
                          color: warn, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            for (final type in types)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      store.fbType = type.trim();
                      store.refresh();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: store.fbType == type.trim() ? accentSoft : paper,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: store.fbType == type.trim() ? accent : line,
                            width: 1.5),
                      ),
                      child: Text(type.trim(),
                          style: TextStyle(
                              color:
                                  store.fbType == type.trim() ? accent : ink2,
                              fontWeight: store.fbType == type.trim()
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              fontSize: 13)),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Field(
              label: '反馈内容',
              value: store.fbContent,
              hint: '请详细描述您的想法、问题或建议…',
              maxLines: 5,
              onChanged: (v) => store.fbContent = v),
          const Text('上传截图（选填，最多 3 张）',
              style: TextStyle(color: ink2, fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, children: [
            for (final url in store.fbImages)
              Image.network(url, width: 72, height: 72, fit: BoxFit.cover),
            if (store.fbImages.length < 3)
              InkWell(
                onTap: store.pickImage,
                child: Container(
                  width: 72,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: paper,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: line, width: 2)),
                  child: const Text('添加',
                      style: TextStyle(color: ink2, fontSize: 12)),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          Field(
              label: '邮箱（选填）',
              value: store.fbEmail,
              hint: '便于我们回复您',
              onChanged: (v) => store.fbEmail = v),
          MorphCta(
              text: '提交反馈',
              busy: store.busy,
              onTap: store.busy ? () {} : store.submitFeedback),
        ],
      ),
    );
  }
}

const _toolItems = [
  (
    'teleprompter',
    '提词拍摄',
    '口播录制 · 匀速提词',
    Icons.videocam_outlined,
    accentSoft,
    accent
  ),
  ('compress', '图片压缩', '看压缩前后大小', Icons.compress, accentSoft, accent),
  (
    'convert',
    '格式转换',
    'JPG / PNG / WebP 互转',
    Icons.swap_horiz,
    accentSoft,
    accent
  ),
  (
    'resize',
    '改尺寸',
    '宽高、等比、最长边',
    Icons.photo_size_select_large,
    Color(0xFFF2F3F5),
    ink
  ),
  ('crop', '裁剪旋转', '裁剪、旋转与翻转', Icons.crop_rotate, Color(0xFFF2F3F5), ink),
  (
    'watermark',
    '加水印',
    '文字水印 · 实时看效果',
    Icons.branding_watermark,
    warnSoft,
    warn
  ),
  ('idphoto', '证件照', '标准尺寸与换底色', Icons.badge_outlined, warnSoft, warn),
  (
    'stitch',
    '长图拼接',
    '竖拼 / 横拼 · 看拼接效果',
    Icons.view_agenda_outlined,
    accentSoft,
    accent
  ),
  ('exif', '去 EXIF', '清除元数据与定位', Icons.timer_outlined, Color(0xFFF2F3F5), ink),
];

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CenterBar(title: '工具'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                  colors: [Color(0xFF2B2B2B), Color(0xFF1C1C1C)]),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('图片小工具',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('本地处理，不上传服务器',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.7), fontSize: 13)),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: accent.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16)),
                  child: const Text('来自相册 · 结果保存到相册',
                      style: TextStyle(
                          color: Color(0xFF6FD18A),
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const Padding(
              padding: EdgeInsets.only(top: 18, bottom: 12),
              child: Text('推荐工具',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.05,
            children: [
              for (final t in _toolItems)
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => store.openTool(t.$1, t.$2),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                    decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: line)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                              color: t.$5,
                              borderRadius: BorderRadius.circular(14)),
                          child: Icon(t.$4, color: t.$6, size: 20),
                        ),
                        const Spacer(),
                        Text(t.$2,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(t.$3,
                            style: const TextStyle(
                                fontSize: 12, color: ink2, height: 1.3)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('二期可考虑',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD7DBE2))),
            child: Column(
              children: [
                for (final item in ['GIF 压缩', '视频转 GIF', 'PDF ↔ 图片', '提取文字'])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Text(item, style: const TextStyle(fontSize: 14)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(12)),
                          child: const Text('二期',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: ink2,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ToolWorkPage extends StatefulWidget {
  const ToolWorkPage({super.key, required this.store});
  final Store store;

  @override
  State<ToolWorkPage> createState() => _ToolWorkPageState();
}

class _ToolWorkPageState extends State<ToolWorkPage> {
  final picker = ImagePicker();
  final List<XFile> files = [];
  bool busy = false;
  bool previewing = false;
  String? afterPath;
  int _previewSeq = 0;
  Timer? _previewTimer;

  int quality = 70;
  String format = 'jpg';
  int width = 1080;
  /// null=按宽度等比；有值则按手动高度出图
  int? heightPx;
  bool resizeKeepRatio = true;
  int rotate = 90;
  int stitchGap = 16;
  String watermark = '极速喵';
  /// single | tile
  String wmMode = 'single';
  /// br bl tr tl c
  String wmPos = 'br';
  double wmOpacity = 0.7;
  String idSize = '1cun';
  int bgColor = 0xFFFFFFFF;
  bool stitchVertical = true;

  bool fromCompress = false;
  bool savedDone = false;
  int? beforeBytes;
  int? afterBytes;
  String? pixelLabel;

  Store get store => widget.store;

  String? get _originPath => files.isEmpty ? null : files.first.path;

  @override
  void initState() {
    super.initState();
    final seed = store.toolSeedPath;
    fromCompress = store.toolFromCompress;
    if (seed != null && seed.isNotEmpty) {
      store.toolSeedPath = null;
      files.add(XFile(seed));
      afterPath = seed;
      // 从转换/改尺寸返回压缩页时，仍视为已保存，可继续调整
      if (store.toolId == 'compress' && !fromCompress) {
        savedDone = true;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _refreshMeta();
        _schedulePreview();
      });
    }
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  String _fmtSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
    return '$bytes B';
  }

  Future<void> _refreshMeta() async {
    final origin = _originPath;
    if (origin == null) return;
    try {
      final before = await File(origin).length();
      String? pixels = pixelLabel;
      final size = await imagePixelSize(origin);
      if (size != null) {
        pixels = '${size.width}×${size.height}';
      }
      int? after;
      final ap = afterPath;
      if (ap != null && ap.isNotEmpty) {
        after = await File(ap).length();
      }
      if (!mounted) return;
      setState(() {
        beforeBytes = before;
        afterBytes = after;
        if (pixels != null) pixelLabel = pixels;
      });
    } catch (_) {}
  }

  void _schedulePreview() {
    _previewTimer?.cancel();
    if (files.isEmpty) return;
    _previewTimer = Timer(const Duration(milliseconds: 320), _runPreview);
  }

  Future<void> _runPreview() async {
    if (files.isEmpty || !mounted) return;
    final seq = ++_previewSeq;
    setState(() => previewing = true);
    try {
      final result = await _process(saveGallery: false);
      if (!mounted || seq != _previewSeq) return;
      setState(() {
        afterPath = result.path;
        previewing = false;
        savedDone = false;
      });
      await _refreshMeta();
    } catch (_) {
      if (!mounted || seq != _previewSeq) return;
      setState(() => previewing = false);
    }
  }

  Future<LocalToolResult> _process({required bool saveGallery}) {
    final path = files.first.path;
    return switch (store.toolId) {
      'compress' =>
        compressImage(path, quality: quality, saveGallery: saveGallery),
      'convert' =>
        convertImage(path, format, saveGallery: saveGallery),
      'resize' => resizeImage(
            path,
            width: width,
            height: resizeKeepRatio ? null : heightPx,
            saveGallery: saveGallery,
          ),
      'crop' => rotate == 0
          ? cropCenter(path, saveGallery: saveGallery)
          : rotateImage(path, rotate, saveGallery: saveGallery),
      'watermark' => watermarkImage(
          path,
          watermark,
          mode: wmMode,
          pos: wmPos,
          opacity: wmOpacity,
          saveGallery: saveGallery,
        ),
      'exif' => stripExif(path, saveGallery: saveGallery),
      'idphoto' => idPhoto(
          path,
          width: idSize == '2cun'
              ? 413
              : idSize == 'passport'
                  ? 390
                  : 295,
          height: idSize == '2cun'
              ? 579
              : idSize == 'passport'
                  ? 567
                  : 413,
          bg: bgColor,
          saveGallery: saveGallery,
        ),
      'stitch' => stitchImages(files.map((e) => e.path).toList(),
          vertical: stitchVertical,
          gap: stitchGap,
          saveGallery: saveGallery),
      _ => throw Exception('未知工具'),
    };
  }

  void _restore() {
    _previewTimer?.cancel();
    _previewSeq++;
    setState(() {
      quality = 70;
      format = 'jpg';
      width = 1080;
      heightPx = null;
      resizeKeepRatio = true;
      rotate = 90;
      watermark = '极速喵';
      wmMode = 'single';
      wmPos = 'br';
      wmOpacity = 0.7;
      idSize = '1cun';
      bgColor = 0xFFFFFFFF;
      stitchVertical = true;
      stitchGap = 16;
      previewing = false;
      savedDone = false;
      // 效果侧直接回到原图，不自动再套一层处理
      afterPath = _originPath;
      afterBytes = beforeBytes;
    });
    if (store.toolId == 'watermark' || store.toolId == 'stitch') {
      _schedulePreview();
    }
  }

  void _onParamChanged(VoidCallback apply) {
    setState(() {
      apply();
      savedDone = false;
    });
    _schedulePreview();
  }

  Future<void> pick({bool multi = false}) async {
    if (multi) {
      await _pickStitch(append: false);
      return;
    }
    final file =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (file == null) return;
    setState(() {
      files
        ..clear()
        ..add(file);
      afterPath = file.path;
      fromCompress = false;
      savedDone = false;
      beforeBytes = null;
      afterBytes = null;
      pixelLabel = null;
    });
    await _refreshMeta();
    _schedulePreview();
  }

  /// 拼接：直接打开相册多选；页内可删、拖动排序、再添加。
  Future<void> _pickStitch({required bool append}) async {
    if (append && files.length >= 9) {
      store.show('最多 9 张');
      return;
    }
    final list = await picker.pickMultiImage(imageQuality: 95);
    if (!mounted || list.isEmpty) return;
    setState(() {
      if (!append) {
        files
          ..clear()
          ..addAll(list.take(9));
      } else {
        final room = 9 - files.length;
        files.addAll(list.take(room));
      }
      afterPath = files.isEmpty ? null : files.first.path;
      fromCompress = false;
      savedDone = false;
    });
    if (files.length < 2) {
      store.show('至少需要 2 张图才能拼接');
    }
    _schedulePreview();
  }

  void _removeStitchAt(int index) {
    if (index < 0 || index >= files.length) return;
    setState(() {
      files.removeAt(index);
      afterPath = files.isEmpty ? null : files.first.path;
      savedDone = false;
    });
    if (files.isEmpty) {
      store.show('已清空，请重新添加');
    } else if (files.length == 1) {
      store.show('至少再留 2 张才能拼接，可继续添加');
    }
    if (files.length >= 2) {
      _schedulePreview();
    } else {
      setState(() => afterPath = files.isEmpty ? null : files.first.path);
    }
  }

  void _reorderStitch(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final item = files.removeAt(oldIndex);
      files.insert(newIndex, item);
      savedDone = false;
    });
    _schedulePreview();
  }

  Future<void> run() async {
    if (files.isEmpty) {
      store.show('请先选择图片');
      return;
    }
    if (store.toolId == 'stitch' && files.length < 2) {
      store.show('至少需要 2 张图才能拼接');
      return;
    }
    setState(() => busy = true);
    try {
      final result = await _process(saveGallery: true);
      if (mounted) {
        setState(() {
          afterPath = result.path;
          if (store.toolId == 'compress') savedDone = true;
        });
        await _refreshMeta();
      }
      store.show(result.message);
    } catch (e) {
      store.show(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _carryTo(String id, String title) {
    final path = afterPath ?? _originPath;
    if (path == null || path.isEmpty) {
      store.show('请先保存压缩结果');
      return;
    }
    store.openTool(id, title,
        seedPath: path, fromCompress: true, stackSeed: path);
  }

  Widget _effectPreview({double height = 240, String? label}) {
    final path = afterPath ?? _originPath;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label,
              style: const TextStyle(
                  fontSize: 11, color: ink2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: double.infinity,
            height: height,
            color: bg,
            alignment: Alignment.center,
            child: path == null
                ? const Text('—', style: TextStyle(color: ink2))
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        File(path),
                        fit: BoxFit.contain,
                        key: ValueKey(path),
                      ),
                      if (previewing)
                        const ColoredBox(
                          color: Color(0x33000000),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _stitchThumbs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 88,
          child: Row(
            children: [
              Expanded(
                child: ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  buildDefaultDragHandles: false,
                  itemCount: files.length,
                  onReorder: _reorderStitch,
                  proxyDecorator: (child, index, animation) {
                    return Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(12),
                      child: child,
                    );
                  },
                  itemBuilder: (context, index) {
                    final f = files[index];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey('${f.path}-$index'),
                      index: index,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(File(f.path),
                                    width: 72, height: 72, fit: BoxFit.cover),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => _removeStitchAt(index),
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.72),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close,
                                        size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 6,
                                bottom: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.45),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text('${index + 1}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (files.length < 9)
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: InkWell(
                    onTap: () => _pickStitch(append: true),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: line, style: BorderStyle.solid),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add, color: ink2),
                          SizedBox(height: 2),
                          Text('再添加',
                              style: TextStyle(fontSize: 11, color: ink2)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text('点 × 删除 · 长按拖动调顺序 · 点 + 再添加',
            style: TextStyle(fontSize: 12, color: ink2, height: 1.45)),
      ],
    );
  }

  Widget _actionRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: busy ? null : _restore,
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('恢复',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: Cta(
              text: busy ? '保存中…' : '保存到相册',
              color: accent,
              onTap: busy ? () {} : run),
        ),
      ],
    );
  }

  Widget _sizeCompare() {
    final before = beforeBytes;
    final after = afterBytes;
    if (before == null) return const SizedBox.shrink();
    final saved =
        after == null ? null : (before - after).clamp(0, before);
    final pct = (after != null && before > 0)
        ? (((before - after).clamp(0, before) / before) * 100).round()
        : null;
    Widget card(String lab, String num, String sub, {bool good = false}) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: line)),
          child: Column(
            children: [
              Text(lab, style: const TextStyle(fontSize: 11, color: ink2)),
              const SizedBox(height: 6),
              Text(num,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: good ? accent : ink)),
              const SizedBox(height: 4),
              Text(sub,
                  style: const TextStyle(fontSize: 11, color: ink2),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            card('压缩前', _fmtSize(before),
                pixelLabel == null ? '原图体积' : '原图像素 $pixelLabel'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('→',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700, color: ink2)),
            ),
            card(
              '压缩后',
              after == null ? '计算中…' : _fmtSize(after),
              pct == null
                  ? '调质量后更新'
                  : (pct > 0 ? '约节省 $pct%' : '体积变化很小'),
              good: true,
            ),
          ],
        ),
        if (saved != null && saved > 1024) ...[
          const SizedBox(height: 8),
          Text('已减小 ${_fmtSize(saved)}',
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: accent)),
        ],
      ],
    );
  }

  Widget _continuePanel() {
    final after = afterBytes;
    final title = after == null
        ? '已保存，还要继续调整吗？'
        : '已保存（${_fmtSize(after)}），还要继续调整吗？';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
        gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF7FBF8), Colors.white]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('把刚压好的图直接带进对应工具，不用重新选图。',
              style: TextStyle(fontSize: 12, color: ink2, height: 1.5)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Cta(
                    text: '转换格式',
                    color: accent,
                    onTap: () => _carryTo('convert', '格式转换')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton(
                    onPressed: () => _carryTo('resize', '改尺寸'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('改尺寸',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = store.toolId;
    final hint = switch (id) {
      'compress' => '本地处理，图片不会上传 · 调质量实时看压缩前后大小',
      'stitch' => '本地拼接 · 从相册多选；可删除、长按拖动调顺序，下面看效果',
      'watermark' => '本地加水印 · 改文字 / 位置 / 方式，预览立刻变',
      _ => '本地处理，图片不会上传 · 调参实时看效果',
    };
    return PageScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CenterBar(title: store.toolTitle, onBack: store.back),
          Text(hint, style: const TextStyle(color: ink2, fontSize: 12)),
          const SizedBox(height: 14),
          if (fromCompress && files.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: accentSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withOpacity(0.25)),
              ),
              child: Text(
                id == 'resize'
                    ? '已载入压缩后的图${pixelLabel == null ? '' : '（$pixelLabel）'}，可直接改宽高'
                    : '已载入压缩后的图${beforeBytes == null ? '' : '（${_fmtSize(beforeBytes!)}）'}，可直接选格式保存',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: accent),
              ),
            ),
          ],
          if (files.isEmpty)
            InkWell(
              onTap: () => pick(multi: id == 'stitch'),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                height: 160,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: paper,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: line)),
                child: Text(
                    id == 'stitch' ? '从相册选择多张图片' : '从相册选择图片',
                    style: const TextStyle(color: ink2)),
              ),
            )
          else if (id == 'stitch') ...[
            _stitchThumbs(),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: line),
              ),
              child: _effectPreview(
                height: stitchVertical ? 280 : 160,
                label: '拼接效果预览',
              ),
            ),
            if (files.length >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: Text(
                    stitchVertical
                        ? '竖拼 · ${files.length} 张'
                        : '横拼 · ${files.length} 张',
                    style: const TextStyle(fontSize: 12, color: ink2),
                  ),
                ),
              ),
          ] else ...[
            _effectPreview(),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => pick(),
                icon: const Icon(Icons.photo_library_outlined, size: 16),
                label: const Text('更换图片'),
              ),
            ),
            if (id == 'compress') ...[
              const SizedBox(height: 8),
              _sizeCompare(),
            ],
          ],
          const SizedBox(height: 12),
          ..._options(),
          const SizedBox(height: 12),
          if (files.isNotEmpty)
            _actionRow()
          else
            Cta(
                text: id == 'stitch' ? '从相册选择多张图片' : '请先选择图片',
                color: accent,
                onTap: () => pick(multi: id == 'stitch')),
          if (id == 'compress' && savedDone && files.isNotEmpty) _continuePanel(),
        ],
      ),
    );
  }

  List<Widget> _options() {
    switch (store.toolId) {
      case 'compress':
        return [
          Text('压缩质量 $quality',
              style: const TextStyle(fontSize: 13, color: ink2)),
          Slider(
              value: quality.toDouble(),
              min: 30,
              max: 90,
              divisions: 12,
              activeColor: accent,
              onChanged: (v) =>
                  _onParamChanged(() => quality = v.round())),
        ];
      case 'convert':
        return [
          const Text('目标格式', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final f in ['jpg', 'png', 'webp'])
              _toolChip(
                  label: f.toUpperCase(),
                  selected: format == f,
                  onSelected: (_) =>
                      _onParamChanged(() => format = f)),
          ]),
          if (format == 'webp')
            const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('当前 WebP 会先导出为高质量 JPG',
                    style: TextStyle(fontSize: 12, color: ink2))),
        ];
      case 'resize':
        return [
          const Text('尺寸', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _toolChip(
                label: '等比缩放',
                selected: resizeKeepRatio,
                onSelected: (_) =>
                    _onParamChanged(() => resizeKeepRatio = true)),
            _toolChip(
                label: '自由宽高',
                selected: !resizeKeepRatio,
                onSelected: (_) => _onParamChanged(() {
                      resizeKeepRatio = false;
                      heightPx ??= (width * 9 / 16).round().clamp(100, 8000);
                    })),
          ]),
          const SizedBox(height: 12),
          Field(
              label: '宽度（px）',
              value: '$width',
              hint: '例如 1080',
              onChanged: (v) {
                final n = int.tryParse(v.trim());
                if (n == null) return;
                width = n.clamp(50, 8000);
                _schedulePreview();
              }),
          if (!resizeKeepRatio)
            Field(
                label: '高度（px）',
                value: '${heightPx ?? (width * 9 / 16).round()}',
                hint: '例如 1920',
                onChanged: (v) {
                  final n = int.tryParse(v.trim());
                  if (n == null) return;
                  heightPx = n.clamp(50, 8000);
                  _schedulePreview();
                }),
          Text(
              resizeKeepRatio
                  ? '也可拖动：宽度 $width px（高度等比）'
                  : '也可拖动：宽度 $width × 高度 ${heightPx ?? '-'} px',
              style: const TextStyle(fontSize: 13, color: ink2)),
          Slider(
              value: width.toDouble().clamp(200, 3000),
              min: 200,
              max: 3000,
              divisions: 28,
              activeColor: accent,
              onChanged: (v) =>
                  _onParamChanged(() => width = v.round())),
        ];
      case 'crop':
        return [
          const Text('操作', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _toolChip(
                label: '居中裁方',
                selected: rotate == 0,
                onSelected: (_) => _onParamChanged(() => rotate = 0)),
            _toolChip(
                label: '旋转 90°',
                selected: rotate == 90,
                onSelected: (_) => _onParamChanged(() => rotate = 90)),
            _toolChip(
                label: '旋转 180°',
                selected: rotate == 180,
                onSelected: (_) => _onParamChanged(() => rotate = 180)),
          ]),
        ];
      case 'watermark':
        return [
          Field(
              label: '水印文字',
              value: watermark,
              hint: '极速喵',
              onChanged: (v) {
                watermark = v;
                _schedulePreview();
              }),
          const SizedBox(height: 12),
          const Text('水印方式', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _toolChip(
                label: '单条',
                selected: wmMode == 'single',
                onSelected: (_) =>
                    _onParamChanged(() => wmMode = 'single')),
            _toolChip(
                label: '平铺',
                selected: wmMode == 'tile',
                onSelected: (_) =>
                    _onParamChanged(() => wmMode = 'tile')),
          ]),
          if (wmMode == 'single') ...[
            const SizedBox(height: 12),
            const Text('位置', style: TextStyle(fontSize: 13, color: ink2)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in [
                ('br', '右下'),
                ('bl', '左下'),
                ('tr', '右上'),
                ('tl', '左上'),
                ('c', '居中'),
              ])
                _toolChip(
                    label: e.$2,
                    selected: wmPos == e.$1,
                    onSelected: (_) =>
                        _onParamChanged(() => wmPos = e.$1)),
            ]),
          ],
          const SizedBox(height: 12),
          Text('透明度 ${(wmOpacity * 100).round()}%',
              style: const TextStyle(fontSize: 13, color: ink2)),
          Slider(
              value: wmOpacity,
              min: 0.2,
              max: 1.0,
              divisions: 16,
              activeColor: accent,
              onChanged: (v) => _onParamChanged(() => wmOpacity = v)),
        ];
      case 'idphoto':
        return [
          const Text('规格', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _toolChip(
                label: '一寸',
                selected: idSize == '1cun',
                onSelected: (_) =>
                    _onParamChanged(() => idSize = '1cun')),
            _toolChip(
                label: '二寸',
                selected: idSize == '2cun',
                onSelected: (_) =>
                    _onParamChanged(() => idSize = '2cun')),
            _toolChip(
                label: '护照',
                selected: idSize == 'passport',
                onSelected: (_) =>
                    _onParamChanged(() => idSize = 'passport')),
          ]),
          const SizedBox(height: 12),
          const Text('底色', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _toolChip(
                label: '白底',
                selected: bgColor == 0xFFFFFFFF,
                onSelected: (_) =>
                    _onParamChanged(() => bgColor = 0xFFFFFFFF)),
            _toolChip(
                label: '蓝底',
                selected: bgColor == 0xFF438EDB,
                onSelected: (_) =>
                    _onParamChanged(() => bgColor = 0xFF438EDB)),
            _toolChip(
                label: '红底',
                selected: bgColor == 0xFFD94B4B,
                onSelected: (_) =>
                    _onParamChanged(() => bgColor = 0xFFD94B4B)),
          ]),
        ];
      case 'stitch':
        return [
          const Text('拼接方向', style: TextStyle(fontSize: 13, color: ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            _toolChip(
                label: '竖拼',
                selected: stitchVertical,
                onSelected: (_) =>
                    _onParamChanged(() => stitchVertical = true)),
            _toolChip(
                label: '横拼',
                selected: !stitchVertical,
                onSelected: (_) =>
                    _onParamChanged(() => stitchVertical = false)),
          ]),
          const SizedBox(height: 12),
          Text('图间距 $stitchGap px',
              style: const TextStyle(fontSize: 13, color: ink2)),
          Slider(
              value: stitchGap.toDouble(),
              min: 0,
              max: 48,
              divisions: 24,
              activeColor: accent,
              onChanged: (v) =>
                  _onParamChanged(() => stitchGap = v.round())),
        ];
      default:
        return [
          const Text('将重新编码图片以清除 EXIF',
              style: TextStyle(fontSize: 13, color: ink2))
        ];
    }
  }
}
