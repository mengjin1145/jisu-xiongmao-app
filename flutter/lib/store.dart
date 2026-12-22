import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fluwx/fluwx.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'app_notice.dart';
import 'app_update.dart';
import 'cover_cache.dart';
import 'stats_heartbeat.dart';
import 'video_save.dart';
import 'tools_local.dart';

/// 客户端来源，交给后端记到用户/解析；小程序端传 mp
const String kClientSource = 'app';

class Store extends ChangeNotifier {
  String baseUrl = defaultBaseUrl();
  String token = '';
  String route = 'home';
  final List<String> _stack = [];
  String? toast;
  bool busy = false;
  bool loginPrompt = false;

  final AppUpdateService _appUpdate = AppUpdateService();
  final StatsHeartbeat _stats = StatsHeartbeat();
  final AppNoticeStore _noticeStore = AppNoticeStore();
  /// 有新版本可更新（点「稍后」后仍保留，供首页条 / 设置入口）
  AppUpdateInfo? availableUpdate;
  /// 触发更新弹窗；点「稍后」会清空，不等于没有更新
  AppUpdateInfo? updatePrompt;
  /// 当前更新弹窗是否强制（低于后台 minVersionCode）
  bool updateForce = false;
  bool updateDownloading = false;
  double updateProgress = 0;
  /// 本会话已点「稍后」：隐藏首页黄条，设置里仍显示「有更新」
  bool updateBannerDismissed = false;
  String appVersionLabel = 'v1.0.4';

  bool get hasAvailableUpdate => availableUpdate != null;
  bool get showUpdateBanner =>
      availableUpdate != null && !updateBannerDismissed;

  List<AppNotice> notices = [];
  AppNotice? notice;
  AppNotice? noticePrompt;
  bool noticeBannerVisible = false;
  bool _noticeLaterThisSession = false;

  String phone = '';
  String code = '';
  int codeLeft = 0;
  bool codeSending = false;
  Timer? _codeTimer;
  String password = '';
  String password2 = '';
  String inviteInput = '';
  /// 卡密兑换输入
  String redeemCode = '';
  /// code=验证码登录 | password=密码登录 | reset=找回密码
  String authTab = 'code';
  /// 登录前须勾选用户协议与隐私政策（默认已勾选，可取消）
  bool agreeLegal = true;
  /// 密码登录是否明文显示密码
  bool showPassword = false;
  String docTitle = '';
  String docKey = '';
  String toolId = '';
  String toolTitle = '';
  /// 打开工具页时预载入的本地图片路径（如压缩完成后带入转换/改尺寸）
  String? toolSeedPath;
  /// 当前工具图是否来自压缩结果
  bool toolFromCompress = false;
  /// 工具页内切换（压缩→转换/改尺寸）的返回栈
  final List<Map<String, String?>> _toolStack = [];
  /// 应用内打开外链
  String webUrl = '';
  String webTitle = '';
  /// 轮播等：App 内中转进小程序（不加载远程 HTML，避免证书/无法访问）
  String mpJumpPath = '';
  String mpJumpTitle = '';
  String mpJumpWxUrl = '';
  String teleprompterScript = '';
  double teleprompterFontSize = 28;
  double teleprompterSpeed = 40;
  /// true = 智能跟语速；false = 匀速
  bool teleprompterSmart = false;
  /// 后台 ASR：device / xfyun / aliyun / tencent
  String asrProvider = 'device';
  String asrLabel = '端上引擎';
  String asrHint = '';
  String link = '';
  /// 已消费过的剪贴板原文；相同内容不再自动填入输入框，避免解析后反复粘贴同一条
  String lastConsumedClipboard = '';
  /// 首页「加速下载」进入：解析成功后自动走加速下载
  bool preferFastAfterParse = false;
  /// 解析预览：次数用完时弹出「看广告 / 开通免广告」
  bool adGatePrompt = false;
  /// 看广告下载成功后：一次「开通免广告」引导
  bool noAdGuidePrompt = false;
  /// 已去小程序看广告，回 App 后自动继续下载
  bool awaitingAdReturn = false;
  String pendingDownloadMode = 'normal';
  /// 刚通过看广告获得次数，下一次普通下载成功后引导「开通免广告」
  bool pendingNoAdGuide = false;

  Map<String, dynamic>? user;
  Map<String, dynamic>? parsed;
  List<Map<String, dynamic>> downloads = [];
  String filter = 'all';
  bool downloading = false;
  double downloadProgress = 0;
  String downloadHint = '';
  String downloadCoverKey = '';
  String downloadCoverUrl = '';
  String? playingUrl;
  String? playingTitle;
  final Map<String, String> localVideos = {};
  /// taskId → 原始分享链接，供下载详情「重新解析」使用
  final Map<String, String> localSourceUrls = {};

  /// 本地已隐藏的下载记录 id（云端仍保留）
  Set<String> hiddenDownloadIds = {};
  List<Map<String, dynamic>> plans = [];
  String selectedPlan = 'pack30';
  Map<String, String> texts = {};
  List<Map<String, dynamic>> homeCarousel = [];

  Map<String, dynamic>? affiliate;
  List<Map<String, dynamic>> commissions = [];
  List<Map<String, dynamic>> invitees = [];
  List<Map<String, dynamic>> promotions = [];
  List<Map<String, dynamic>> promotionsAll = [];
  int promotionTotal = 0;
  Map<String, dynamic>? account;
  bool showWithdraw = false;
  String payChannel = 'alipay';
  String payAccount = '';
  String withdrawAmount = '';
  String? payQr;
  int? payWatchOrderId;

  String fbType = '功能新增';
  String fbContent = '';
  String fbEmail = '';
  List<String> fbImages = [];

  String t(String key, String fallback) {
    final value = texts[key];
    if (value == null || value.trim().isEmpty) return fallback;
    return value;
  }

  Future<void> init() async {
    final p = await prefs();
    // 线上固定接口，覆盖本地曾保存的调试地址
    baseUrl = defaultBaseUrl();
    await p.setString('base', baseUrl);
    token = p.getString('token') ?? '';
    route = 'home';
    try {
      final name = await _appUpdate.localVersionName();
      final code = await _appUpdate.localVersionCode();
      appVersionLabel = 'v$name+$code';
    } catch (_) {}
    notifyListeners();
    // 首页先出壳；配置/用户/下载并行拉，更新与心跳不挡首屏
    unawaited(_bootAfterPrefs());
  }

  Future<void> _bootAfterPrefs() async {
    try {
      await loadPublic();
      if (token.isNotEmpty) {
        await Future.wait([
          loadUser(),
          _loadLocalVideos(),
          loadDownloads(),
        ]);
      }
      unawaited(reportHeartbeat(force: true));
      unawaited(checkAppUpdate());
    } catch (e) {
      show(e.toString());
    }
  }

  /// 安装/活跃心跳；失败静默。force=true 时跳过 5 分钟节流（冷启动用）。
  Future<void> reportHeartbeat({bool force = false}) async {
    await _stats.ping(
      _api(),
      inviteCode: parseInviteCode(inviteInput),
      force: force,
    );
  }

  bool get loggedIn => token.isNotEmpty;

  bool get hasPassword {
    final u = user;
    if (u == null) return false;
    final v = u['hasPassword'] ?? u['has_password'];
    return v == true || v == 1 || v == '1' || v == 'true';
  }

  /// 设置页展示用版本号（不含 build）
  String get appVersionShort {
    final label =
        appVersionLabel.isNotEmpty ? appVersionLabel : t('common.version', 'v1.0.0');
    final i = label.indexOf('+');
    return i > 0 ? label.substring(0, i) : label;
  }

  void refresh() => notifyListeners();

  void openLogin() {
    loginPrompt = false;
    if (authTab != 'code' && authTab != 'password' && authTab != 'reset') {
      authTab = 'code';
    }
    go('login');
    if (authTab == 'code') fillInviteFromClipboard();
  }

  void openSettings() => go('settings');

  void openSetPassword() {
    if (!loggedIn) {
      openLogin();
      return;
    }
    final raw = (user?['phone'] ?? '').toString();
    phone = raw;
    code = '';
    password = '';
    password2 = '';
    go('set-password');
  }

  void openBindEmail() {
    if (!loggedIn) {
      openLogin();
      return;
    }
    phone = (user?['email'] ?? '').toString();
    code = '';
    go('bind-email');
  }

  void openRedeem() {
    if (!loggedIn) {
      openLogin();
      return;
    }
    redeemCode = '';
    go('redeem');
  }

  /// 卡密兑换会员
  Future<void> redeemVip() async {
    if (!loggedIn) {
      openLogin();
      return;
    }
    final code = redeemCode.trim();
    if (code.isEmpty) {
      show('请输入卡密');
      return;
    }
    await _run(() async {
      final data = await _api().post('/api/user/redeem', {
        'card_code': code,
        'code': code,
      });
      if (data['user'] is Map) {
        user = Map<String, dynamic>.from(data['user'] as Map);
      } else {
        await loadUser();
      }
      redeemCode = '';
      show((data['tip'] ?? '兑换成功').toString());
      notifyListeners();
      back();
    });
  }

  String get boundEmail {
    final v = (user?['email'] ?? '').toString().trim();
    return v;
  }

  Future<void> openSystemNotificationSettings() async {
    final ok = await openAppSettings();
    if (!ok) show('请到系统设置中重新授权通知');
  }

  /// 打开后台配置的官方网站（默认 https://www.dcyzq.com/parse/）
  Future<void> openWebsite() async {
    var raw = t('contact.website', 'https://www.dcyzq.com/parse/').trim();
    if (raw.isEmpty) raw = 'https://www.dcyzq.com/parse/';
    if (!raw.contains('://')) raw = 'https://$raw';
    await openInAppWeb(raw, title: '官方网站');
  }

  /// http/https 外链：默认应用内打开；支付 H5 / 微信 scheme 仍走系统。
  Future<void> openInAppWeb(String url, {String? title}) async {
    var raw = url.trim();
    if (raw.isEmpty) {
      show('链接无效');
      return;
    }
    if (!raw.contains('://')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      show('链接无效');
      return;
    }
    webUrl = uri.toString();
    webTitle = (title ?? '').trim().isNotEmpty
        ? title!.trim()
        : (uri.host.isNotEmpty ? uri.host : '网页');
    // 已在网页页时只换地址，避免整页重建
    if (route == 'webview') {
      notifyListeners();
      return;
    }
    go('webview');
  }

  /// 备选：用系统浏览器打开当前或指定外链
  Future<void> openExternalBrowser([String? url]) async {
    var raw = (url ?? webUrl).trim();
    if (raw.isEmpty) {
      show('链接无效');
      return;
    }
    if (!raw.contains('://')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      show('链接无效');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) show('无法打开浏览器');
    } catch (_) {
      show('无法打开浏览器');
    }
  }

  /// 非会员剩余解析次数（会员视为无限）
  int remainingQuota() {
    final u = user;
    if (u == null) return 0;
    if (u['vipActive'] == true || u['isVip'] == true) return -1;
    final raw = u['remaining'] ?? u['downloadQuota'] ?? 0;
    if (raw is int) return raw < 0 ? 0 : raw;
    return int.tryParse('$raw')?.clamp(0, 999999) ?? 0;
  }

  /// 看广告领次数：跳转微信小程序任务中心
  Future<void> openMpWatchAd() async {
    await openMpPath(
      'pages/tasks/tasks',
      failTip: '请打开微信小程序「任务中心」看广告领次数',
    );
  }

  final Fluwx _fluwx = Fluwx();
  bool _wxApiRegistered = false;
  String _wxRegisteredAppId = '';

  Future<bool> _ensureWxApi(String appId) async {
    final id = appId.trim();
    if (id.isEmpty) return false;
    if (_wxApiRegistered && _wxRegisteredAppId == id) return true;
    try {
      // 安卓/苹果都注册，避免一端走 OpenSDK、一端只走中转页
      final ok = await _fluwx.registerApi(appId: id, doOnIOS: true);
      _wxApiRegistered = ok;
      if (ok) _wxRegisteredAppId = id;
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// 优先 OpenSDK 拉起小程序；失败再走 App 内中转（两端同一路径）
  Future<bool> _openMpBySdk(Map<String, dynamic> data, String fallbackPath) async {
    final sdk = data['openSdk'];
    if (sdk is! Map) return false;
    final appId = (sdk['appId'] ?? '').toString().trim();
    final username = (sdk['username'] ?? '').toString().trim();
    // 原始 ID 须 gh_ 开头；误填开放平台 AppID 时两端 SDK，避免安卓/苹果行为分裂
    if (appId.isEmpty || username.isEmpty || !username.startsWith('gh_')) {
      return false;
    }
    if (!await _ensureWxApi(appId)) return false;
    final installed = await _fluwx.isWeChatInstalled;
    if (!installed) {
      show('请先安装微信');
      return true; // 已给出明确提示，不再走其它跳转
    }
    var path = (sdk['path'] ?? fallbackPath).toString().trim();
    if (path.startsWith('/')) path = path.substring(1);
    try {
      final ok = await _fluwx.open(
        target: MiniProgram(
          username: username,
          path: path.isEmpty ? null : path,
          miniProgramType: WXMiniProgramType.release,
        ),
      );
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// 打开微信小程序指定页面（与轮播一致：优先 OpenSDK，否则 App 内中转，两端相同）
  Future<void> openMpPath(String path, {String? failTip}) async {
    final jump =
        path.trim().replaceFirst(RegExp(r'^/'), '').trim();
    final target = jump.isEmpty ? 'pages/index/index' : jump;
    show('正在打开微信小程序…');
    try {
      final data = await _api().get(
          '/api/config/mp-open-link?path=${Uri.encodeComponent(target)}');
      if (await _openMpBySdk(data, target)) return;
    } catch (_) {
      // 接口失败仍走中转页
    }
    await openMpViaH5(target, title: '打开小程序');
  }

  void dismissLoginPrompt() {
    loginPrompt = false;
    notifyListeners();
  }

  void setAuthTab(String tab) {
    authTab = tab;
    if (tab != 'password') showPassword = false;
    notifyListeners();
    if (tab == 'code') fillInviteFromClipboard();
  }

  void toggleAgreeLegal() {
    agreeLegal = !agreeLegal;
    notifyListeners();
  }

  void toggleShowPassword() {
    showPassword = !showPassword;
    notifyListeners();
  }

  bool _ensureAgreeLegal() {
    if (agreeLegal) return true;
    show('请先勾选同意用户服务协议与隐私政策');
    return false;
  }

  /// 从剪贴板识别邀请码或邀请链接，自动填入注册页邀请码框。
  Future<void> fillInviteFromClipboard() async {
    if (inviteInput.trim().isNotEmpty) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final code = parseInviteCode(data?.text ?? '');
      if (code == null || inviteInput.trim().isNotEmpty) return;
      inviteInput = code;
      notifyListeners();
      show('已自动填入邀请码');
    } catch (_) {}
  }

  void show(String msg) {
    toast = msg;
    notifyListeners();
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (toast == msg) {
        toast = null;
        notifyListeners();
      }
    });
  }

  void go(String id) {
    if (route != 'login' && route != id) _stack.add(route);
    route = id;
    notifyListeners();
    _enter(id);
    if (id == 'login' && authTab == 'code') fillInviteFromClipboard();
  }

  void tab(String id) {
    _stack.clear();
    _toolStack.clear();
    route = id;
    notifyListeners();
    _enter(id);
  }

  /// 系统返回 / 侧滑：有栈或非首页时由 App 消化，不退出。
  bool get canNavigateBack {
    if (showWithdraw || payQr != null || loginPrompt) return true;
    if (_stack.isNotEmpty) return true;
    return route != 'home';
  }

  /// 处理系统返回键 / 侧滑。返回 true 表示已拦截。
  bool handleSystemBack() {
    if (showWithdraw) {
      showWithdraw = false;
      notifyListeners();
      return true;
    }
    if (payQr != null) {
      payQr = null;
      payWatchOrderId = null;
      notifyListeners();
      return true;
    }
    if (loginPrompt) {
      loginPrompt = false;
      notifyListeners();
      return true;
    }
    if (_stack.isNotEmpty || route != 'home') {
      back();
      return true;
    }
    return false;
  }

  void back() {
    if (route == 'tool' && _toolStack.isNotEmpty) {
      final prev = _toolStack.removeLast();
      toolId = prev['id'] ?? 'compress';
      toolTitle = prev['title'] ?? '图片压缩';
      toolSeedPath = prev['seed'];
      toolFromCompress = false;
      notifyListeners();
      return;
    }
    route = _stack.isEmpty ? 'home' : _stack.removeLast();
    notifyListeners();
  }

  Future<void> logout() async {
    token = '';
    user = null;
    final p = await prefs();
    await p.remove('token');
    _stack.clear();
    route = 'home';
    notifyListeners();
  }

  Future<void> saveBase(String url) async {
    baseUrl = url.trim();
    final p = await prefs();
    await p.setString('base', baseUrl);
    notifyListeners();
  }

  void openDoc(String key, String title) {
    docKey = key;
    docTitle = title;
    go('doc');
    _run(loadPublic, quiet: true);
  }

  void openTool(String id, String title,
      {String? seedPath,
      bool fromCompress = false,
      String? stackSeed}) {
    if (id == 'teleprompter') {
      toolId = id;
      toolTitle = title;
      toolSeedPath = null;
      toolFromCompress = false;
      go('teleprompter');
      return;
    }
    // 同在工具页内切换时入栈，便于返回上一工具
    if (route == 'tool' && toolId.isNotEmpty && toolId != id) {
      _toolStack.add({
        'id': toolId,
        'title': toolTitle,
        'seed': stackSeed,
      });
    }
    toolId = id;
    toolTitle = title;
    toolSeedPath = seedPath;
    toolFromCompress = fromCompress && seedPath != null && seedPath.isNotEmpty;
    if (route == 'tool') {
      notifyListeners();
    } else {
      go('tool');
    }
  }

  Future<void> sendCode({String? scene}) async {
    if (codeLeft > 0 || codeSending) return;
    final account = phone.trim();
    final useScene = scene ??
        (authTab == 'reset'
            ? 'reset'
            : authTab == 'code'
                ? 'login'
                : 'register');
    final isPhone = RegExp(r'^1\d{10}$').hasMatch(account);
    final isEmail =
        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(account);
    if (useScene == 'reset') {
      if (!isPhone && !isEmail) {
        show('请输入手机号或邮箱');
        return;
      }
    } else if (!isPhone) {
      show('手机号格式不正确');
      return;
    }
    codeSending = true;
    notifyListeners();
    try {
      final data = await _api().post('/api/user/send-code', {
        'account': account,
        'phone': isPhone ? account : null,
        'scene': useScene,
      });
      final tip = (data['tip'] ?? '').toString().trim();
      show(tip.isNotEmpty
          ? tip
          : (isEmail ? '验证码已发送到邮箱' : '验证码已发送'));
      _startCodeCountdown();
    } catch (e) {
      show(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      codeSending = false;
      notifyListeners();
    }
  }

  Future<void> sendCodeForSetPassword() => sendCode(scene: 'reset');

  Future<void> sendBindEmailCode() async {
    if (codeLeft > 0 || codeSending) return;
    final email = phone.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      show('邮箱格式不正确');
      return;
    }
    codeSending = true;
    notifyListeners();
    try {
      final data =
          await _api().post('/api/user/send-bind-email-code', {'email': email});
      final tip = (data['tip'] ?? '').toString().trim();
      show(tip.isNotEmpty ? tip : '验证码已发送到邮箱');
      _startCodeCountdown();
    } catch (e) {
      show(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      codeSending = false;
      notifyListeners();
    }
  }

  Future<void> bindEmail() async {
    if (!loggedIn) {
      openLogin();
      return;
    }
    final email = phone.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      show('邮箱格式不正确');
      return;
    }
    if (code.length < 4) {
      show('请输入验证码');
      return;
    }
    await _run(() async {
      final data = await _api().post('/api/user/bind-email', {
        'email': email,
        'code': code,
      });
      user = asMap(data);
      if (user == null || user!.isEmpty) {
        await loadUser();
      }
      code = '';
      show('邮箱已绑定');
      back();
    });
  }

  Future<void> setPasswordFromSettings() async {
    if (!loggedIn) {
      openLogin();
      return;
    }
    final raw = (user?['phone'] ?? phone).toString();
    if (!RegExp(r'^1\d{10}$').hasMatch(raw)) {
      show('手机号无效，请重新登录后再试');
      return;
    }
    if (code.length < 4) {
      show('请输入验证码');
      return;
    }
    if (password.length < 6) {
      show('密码至少 6 位');
      return;
    }
    if (password != password2) {
      show('两次输入的密码不一致');
      return;
    }
    final firstSet = !hasPassword;
    await _run(() async {
      final data = await _api().post('/api/user/reset-password', {
        'phone': raw,
        'code': code,
        'password': password,
      });
      token = (data['token'] ?? token).toString();
      user = asMap(data['user']);
      if (user != null) {
        user = {...user!, 'hasPassword': true};
      }
      final p = await prefs();
      if (token.isNotEmpty) await p.setString('token', token);
      code = '';
      password = '';
      password2 = '';
      show(firstSet ? '密码已设置' : '密码已修改');
      back();
    });
  }

  void _startCodeCountdown() {
    _codeTimer?.cancel();
    codeLeft = 60;
    _codeTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (codeLeft <= 1) {
        codeLeft = 0;
        timer.cancel();
        _codeTimer = null;
      } else {
        codeLeft -= 1;
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _codeTimer?.cancel();
    super.dispose();
  }

  Future<void> _afterAuth(Map<String, dynamic> data, String tip) async {
    token = (data['token'] ?? '').toString();
    user = asMap(data['user']);
    final p = await prefs();
    await p.setString('token', token);
    route = _stack.isEmpty ? 'home' : _stack.removeLast();
    await loadDownloads();
    await loadPublic();
    unawaited(reportHeartbeat(force: true));
    show(tip);
  }

  /// 验证码登录（未注册会自动建号；可带邀请码）
  Future<void> loginByCode() async {
    if (!_ensureAgreeLegal()) return;
    if (!RegExp(r'^1\d{10}$').hasMatch(phone)) {
      show('手机号格式不正确');
      return;
    }
    if (code.length < 4) {
      show('请输入验证码');
      return;
    }
    await saveBase(baseUrl);
    await _run(() async {
      final body = <String, dynamic>{
        'phone': phone,
        'code': code,
        'source': kClientSource,
      };
      if (inviteInput.trim().isNotEmpty) {
        final parsed = parseInviteCode(inviteInput);
        body['inviteCode'] =
            (parsed ?? inviteInput.replaceAll('-', '').trim()).toUpperCase();
      }
      final data = await _api().post('/api/user/login-code', body);
      final hadInvite = body.containsKey('inviteCode');
      await _afterAuth(
          data, hadInvite ? '登录成功，已赠送 1 日会员' : '登录成功');
    });
  }

  /// 密码登录：邮箱或手机号 + 密码
  Future<void> loginByPassword() async {
    if (!_ensureAgreeLegal()) return;
    final account = phone.trim();
    final isPhone = RegExp(r'^1\d{10}$').hasMatch(account);
    final isEmail =
        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(account);
    if (!isPhone && !isEmail) {
      show('请输入手机号或邮箱');
      return;
    }
    if (password.length < 6) {
      show('密码至少 6 位');
      return;
    }
    await saveBase(baseUrl);
    await _run(() async {
      final data = await _api().post('/api/user/login', {
        'account': account,
        'password': password,
      });
      await _afterAuth(data, '登录成功');
    });
  }

  /// 兼容旧调用名
  Future<void> login() =>
      authTab == 'code' ? loginByCode() : loginByPassword();

  Future<void> resetPassword() async {
    if (!_ensureAgreeLegal()) return;
    final account = phone.trim();
    final isPhone = RegExp(r'^1\d{10}$').hasMatch(account);
    final isEmail =
        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(account);
    if (!isPhone && !isEmail) {
      show('请输入手机号或邮箱');
      return;
    }
    if (code.length < 4) {
      show('请输入验证码');
      return;
    }
    if (password.length < 6) {
      show('密码至少 6 位');
      return;
    }
    if (password != password2) {
      show('两次输入的密码不一致');
      return;
    }
    await saveBase(baseUrl);
    await _run(() async {
      final data = await _api().post('/api/user/reset-password', {
        'account': account,
        if (isPhone) 'phone': account,
        'code': code,
        'password': password,
      });
      await _afterAuth(data, '密码已重置，已自动登录');
    });
  }

  Future<void> parseLink({bool failToFeedback = false}) async {
    if (!loggedIn) {
      loginPrompt = true;
      notifyListeners();
      return;
    }
    final text = link.trim();
    if (text.length < 4) {
      show('请先粘贴视频链接');
      return;
    }
    final toFeedback = failToFeedback || preferFastAfterParse;
    final modeHint = preferFastAfterParse ? 'fast' : 'normal';
    busy = true;
    notifyListeners();
    try {
      final data = await _api().post('/api/parse', {'text': text});
      // pasteText：用户粘贴原文，供下载后「重新解析」使用（勿用 CDN 直链）
      parsed = {
        ...data,
        'fromDownload': false,
        'taskId': '',
        'pasteText': text,
        if ((data['sourceText'] ?? '').toString().trim().isEmpty)
          'sourceText': text,
      };
      // 解析成功：清空输入，并标记该剪贴板内容已用过，回首页不再自动填同一条
      lastConsumedClipboard = text;
      link = '';
      final wantFast = preferFastAfterParse;
      preferFastAfterParse = false;
      go('preview');
      if (wantFast) {
        await startDownload('fast');
      }
    } catch (e) {
      final msg = e.toString().replaceFirst('ApiException: ', '');
      if (msg.contains('登录已过期')) {
        await logout();
        return;
      }
      if (_isVipUpsellError(msg)) {
        preferFastAfterParse = false;
        if (msg.contains('加速')) {
          show('加速下载需开通会员');
          go('vip');
        } else if (msg.contains('次数已用完') || msg.contains('明日再试')) {
          pendingDownloadMode = modeHint;
          adGatePrompt = true;
          notifyListeners();
        } else {
          show(msg);
          go('vip');
        }
        return;
      }
      preferFastAfterParse = false;
      if (toFeedback) {
        openDownloadFailFeedback(
          reason: '解析失败：$msg',
          mode: modeHint,
          video: {
            'pasteText': text,
            'sourceText': text,
          },
        );
      } else {
        show(msg);
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// 剪贴板有新内容且输入框为空时填入；与上次已用内容相同则跳过。
  Future<bool> tryFillLinkFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final text = (data?.text ?? '').trim();
    if (text.isEmpty) return false;
    if (link.trim().isNotEmpty) return false;
    if (text == lastConsumedClipboard) return false;
    link = text;
    lastConsumedClipboard = text;
    notifyListeners();
    show('已粘贴');
    return true;
  }

  Future<void> pasteClipboard() async {
    await tryFillLinkFromClipboard();
  }

  /// 粘贴解析：剪贴板有内容则填入，再解析当前输入框。
  Future<void> pasteAndParse() async {
    if (!loggedIn) {
      loginPrompt = true;
      notifyListeners();
      return;
    }
    final data = await Clipboard.getData('text/plain');
    final clip = (data?.text ?? '').trim();
    if (clip.isNotEmpty) {
      link = clip;
      notifyListeners();
    }
    await parseLink(failToFeedback: true);
  }

  /// 首页「加速下载」：未开通进会员页看权益与价格；已开通再走解析并加速下载。
  Future<void> openFastDownloadEntry() async {
    if (!loggedIn) {
      loginPrompt = true;
      notifyListeners();
      return;
    }
    final u = user ?? {};
    final isVip = u['vipActive'] == true || u['isVip'] == true;
    if (!isVip) {
      _preferTimeVipPlan();
      go('vip');
      return;
    }
    preferFastAfterParse = true;
    await pasteAndParse();
  }

  /// 从加速入口进会员页时，默认选中时长会员套餐（月/季/年），避免落到次数卡。
  void _preferTimeVipPlan() {
    const prefer = ['month', 'quarter', 'year'];
    for (final type in prefer) {
      final hit = plans.any((p) => (p['type'] ?? '').toString() == type);
      if (hit) {
        selectedPlan = type;
        return;
      }
    }
  }

  void clearLink() {
    link = '';
    notifyListeners();
    show('已清空');
  }

  /// 下载失败：带到意见反馈页并预填原因（会员/次数门槛仍走原流程，不进反馈）。
  void openDownloadFailFeedback({
    required String reason,
    required String mode,
    Map<String, dynamic>? video,
  }) {
    final v = video ?? parsed ?? <String, dynamic>{};
    final modeLabel = mode == 'fast' ? '加速下载' : '普通下载';
    final platform = (v['platform'] ?? '').toString().trim();
    final title = (v['title'] ?? '').toString().trim();
    final source = (v['pasteText'] ?? v['sourceText'] ?? link).toString().trim();
    final types =
        t('feedback.types', '功能新增,问题反馈,优化建议').split(RegExp(r'[,，]'));
    final problem = types
        .map((e) => e.trim())
        .firstWhere((e) => e.contains('问题'), orElse: () => '问题反馈');
    fbType = problem;
    final lines = <String>[
      '【$modeLabel失败】',
      if (platform.isNotEmpty) '平台：$platform',
      if (title.isNotEmpty) '标题：$title',
      if (source.isNotEmpty) '链接：$source',
      '原因：${reason.trim().isEmpty ? '未知错误' : reason.trim()}',
    ];
    fbContent = lines.join('\n');
    go('feedback');
  }

  Future<void> startDownload(String mode) async {
    final video = parsed;
    if (video == null) {
      show('请先解析链接');
      return;
    }
    final images = asList(video['imageList']);
    final contentType = (video['contentType'] ?? '').toString();
    final url = (video['downloadUrl'] ?? video['videoUrl'] ?? '').toString();
    // 视频笔记也会带封面进 imageList；有视频直链时优先下视频，避免当成图文。
    final isAlbum = url.isEmpty &&
        images.isNotEmpty &&
        (contentType == 'image_post' ||
            contentType == 'live_photo' ||
            contentType.isEmpty);
    if (isAlbum) {
      await _downloadAlbum(video, images, mode);
      return;
    }
    if (url.isEmpty) {
      openDownloadFailFeedback(
        reason: '没有可下载的地址',
        mode: mode,
        video: video,
      );
      return;
    }
    if (downloading) {
      show('已有下载进行中');
      return;
    }
    var taskId = '';
    busy = true;
    notifyListeners();
    try {
      final author = asMap(video['author'])['nickname']?.toString() ?? '';
      final task = await _api().post('/api/download/task', {
        'videoUrl': url,
        'title': video['title'] ?? '',
        'platform': video['platform'] ?? '',
        'coverUrl': video['coverUrl'] ?? '',
        'author': author,
        'mode': mode,
        'source': kClientSource,
      });
      taskId = (task['id'] ?? '').toString();
      await loadUser();
    } catch (e) {
      final msg = e.toString().replaceFirst('ApiException: ', '');
      if (msg.contains('登录已过期')) {
        await logout();
        return;
      }
      if (_isVipUpsellError(msg)) {
        if (msg.contains('加速')) {
          show('加速下载需开通会员');
          go('vip');
        } else if (msg.contains('次数已用完') || msg.contains('明日再试')) {
          pendingDownloadMode = mode;
          adGatePrompt = true;
          notifyListeners();
        } else {
          show(msg);
          go('vip');
        }
        return;
      }
      openDownloadFailFeedback(reason: msg, mode: mode, video: video);
      return;
    } finally {
      busy = false;
      notifyListeners();
    }

    // 任务一创建就记住用户粘贴的分享链，不依赖下载是否成功
    final existingId = (video['taskId'] ?? '').toString();
    await _rememberSourceForTask(taskId, video);
    if (existingId.isNotEmpty && existingId != taskId) {
      await _rememberSourceForTask(existingId, video);
    }

    final cover = (video['coverUrl'] ?? '').toString();
    final headers = _videoHeaders(video);
    final referer = headers['Referer'] ?? '';
    downloading = true;
    downloadProgress = 0.02;
    downloadHint = (video['title'] ?? '视频').toString();
    downloadCoverKey = taskId.isEmpty ? '' : 'dl_$taskId';
    downloadCoverUrl = cover;
    if (downloadCoverKey.isNotEmpty) {
      ensureCover(downloadCoverKey, cover, referer: referer);
    }
    notifyListeners();
    tab('downloads');
    try {
      final path = await downloadVideoToGallery(
        url,
        headers: headers,
        threads: mode == 'fast' ? 8 : 1,
        onProgress: (p) {
          downloadProgress = p <= 0 ? 0.02 : p;
          notifyListeners();
        },
      );
      if (taskId.isNotEmpty) localVideos[taskId] = path;
      if (existingId.isNotEmpty && existingId != taskId) {
        localVideos[existingId] = path;
      }
      localVideos[url] = path;
      await _saveLocalVideos();
      downloadProgress = 1;
      await loadDownloads();
    } catch (e) {
      openDownloadFailFeedback(
        reason: e.toString().replaceFirst('Exception: ', ''),
        mode: mode,
        video: video,
      );
    } finally {
      downloading = false;
      notifyListeners();
    }
  }

  /// 图文 / 实况：逐条保存，成功后登记后端下载任务，失败条目单独计数。
  Future<void> _downloadAlbum(
      Map<String, dynamic> video, List<dynamic> images, String mode) async {
    final author = asMap(video['author'])['nickname']?.toString() ?? '';
    final firstUrl = images.isEmpty ? '' : _imageUrl(images.first);
    var failed = 0;
    var savedImages = 0;
    var savedLive = 0;
    busy = true;
    notifyListeners();
    try {
      for (var i = 0; i < images.length; i++) {
        final imageUrl = _imageUrl(images[i]);
        if (imageUrl.isNotEmpty) {
          try {
            if (await downloadImageToGallery(imageUrl,
                    index: i, headers: _mediaHeaders(video)) !=
                null) {
              savedImages++;
            }
          } catch (_) {
            failed++;
          }
        }
        final liveUrl = _livePhotoUrl(images[i]);
        if (liveUrl.isNotEmpty) {
          try {
            if (await downloadMediaToGallery(liveUrl,
                    prefix: 'live_$i', headers: _mediaHeaders(video)) !=
                null) {
              savedLive++;
            }
          } catch (_) {
            failed++;
          }
        }
      }
      if (savedImages == 0 && savedLive == 0) {
        openDownloadFailFeedback(
          reason: failed > 0
              ? '图片/实况素材未能写入相册（$failed 项失败），请检查网络或相册权限'
              : '图片/实况素材未能写入相册，请检查网络或相册权限',
          mode: mode,
          video: video,
        );
        return;
      }
      try {
        final task = await _api().post('/api/download/task', {
          'videoUrl': firstUrl,
          'title': video['title'] ?? '',
          'platform': video['platform'] ?? '',
          'coverUrl': video['coverUrl'] ?? '',
          'author': author,
          'mode': mode,
          'source': kClientSource,
        });
        final albumTaskId = (task['id'] ?? '').toString();
        await _rememberSourceForTask(albumTaskId, video);
        await loadDownloads();
      } catch (_) {
        // 登记失败不影响已保存的内容。
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  String _imageUrl(dynamic value) {
    if (value is String) return value.trim();
    final map = asMap(value);
    final candidates = <dynamic>[
      map['url'],
      map['imageUrl'],
      map['downloadUrl'],
      map['src'],
      map['originUrl'],
      map['origin_url'],
      ...asList(map['urlList']),
      ...asList(map['url_list']),
    ];
    for (final item in candidates) {
      final text = (item ?? '').toString().trim();
      if (text.startsWith('http')) return text;
    }
    return '';
  }

  Map<String, String> _mediaHeaders(Map<String, dynamic> video) {
    final platform = (video['platform'] ?? '').toString().toLowerCase();
    final headers = _videoHeaders(video);
    if (platform.contains('小红书') || platform.contains('xiaohongshu')) {
      headers['Referer'] = 'https://www.xiaohongshu.com/';
    } else if (platform.contains('抖音') || platform.contains('douyin')) {
      headers['Referer'] = 'https://www.douyin.com/';
    }
    return headers;
  }

  String _livePhotoUrl(dynamic value) {
    final map = asMap(value);
    final candidates = <dynamic>[
      map['livePhotoUrl'],
      map['live_photo_url'],
      map['liveVideoUrl'],
      map['live_video_url'],
      map['videoUrl'],
    ];
    for (final item in candidates) {
      final text = (item ?? '').toString().trim();
      if (text.startsWith('http')) return text;
    }
    return '';
  }

  Map<String, String> _videoHeaders(Map<String, dynamic> video) {
    final headers = <String, String>{
      'User-Agent':
          'Mozilla/5.0 (iPhone; CPU iPhone OS 16_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Mobile/15E148 Safari/604.1',
      'Accept': '*/*',
    };
    var referer = (video['referer'] ?? '').toString().trim();
    final platform = (video['platform'] ?? '').toString();
    final url = (video['downloadUrl'] ?? video['videoUrl'] ?? '').toString();
    final bili = platform.contains('哔哩') ||
        platform.toLowerCase().contains('bili') ||
        url.contains('bilivideo') ||
        url.contains('bilibili');
    if (referer.isEmpty && bili) referer = 'https://www.bilibili.com/';
    if (bili) {
      headers['Accept'] = 'video/mp4,video/*;q=0.9,*/*;q=0.8';
      headers['Accept-Language'] = 'zh-CN,zh;q=0.9';
    }
    if (referer.isNotEmpty) {
      headers['Referer'] = referer;
      final origin = Uri.tryParse(referer);
      if (origin != null && origin.hasScheme && origin.host.isNotEmpty) {
        headers['Origin'] = '${origin.scheme}://${origin.host}';
      }
    }
    return headers;
  }

  void openDownloadItem(Map<String, dynamic> item) {
    final author = (item['author'] ?? '').toString();
    final url = (item['videoUrl'] ?? '').toString();
    final id = (item['id'] ?? '').toString();
    final source = (localSourceUrls[id] ?? '').trim();
    parsed = {
      'title': item['title'] ?? '未命名视频',
      'platform': item['platform'] ?? '视频',
      'coverUrl': item['coverUrl'] ?? '',
      'author': {'nickname': author.isEmpty ? '未知作者' : author},
      'videoUrl': url,
      'downloadUrl': url,
      // 仅写入记住的分享原文；没有则留空，避免把 CDN 当成可再解析链接
      'sourceUrl': source,
      'pasteText': source,
      'taskId': id,
      'fromDownload': true,
    };
    go('preview');
  }

  /// 下载详情是否已有可播放的本地文件。
  bool hasLocalVideo([Map<String, dynamic>? video]) {
    final v = video ?? parsed;
    if (v == null) return false;
    final id = (v['taskId'] ?? '').toString();
    final remote = (v['downloadUrl'] ?? v['videoUrl'] ?? '').toString();
    final path = id.isNotEmpty
        ? (localVideos[id] ?? localVideos[remote] ?? '')
        : (localVideos[remote] ?? '');
    if (path.isEmpty || path.startsWith('http')) return false;
    try {
      return File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// 优先：用户粘贴原文 > 解析结果分享链；排除 CDN 直链。
  String _originShareText(Map<String, dynamic> video) {
    final candidates = <String>[
      link.trim(),
      (video['pasteText'] ?? '').toString().trim(),
      (video['sourceText'] ?? '').toString().trim(),
      (video['sourceUrl'] ?? '').toString().trim(),
    ];
    for (final c in candidates) {
      if (c.length >= 4 && !_looksLikeMediaCdn(c)) return c;
    }
    return '';
  }

  bool _looksLikeMediaCdn(String text) {
    final t = text.trim().toLowerCase();
    if (!t.startsWith('http')) return false;
    // 整段就是媒体直链，或明显 CDN 域名
    if (RegExp(r'\.(mp4|m3u8|flv|mov|webm)(\?|$)').hasMatch(t)) return true;
    if (t.contains('bilivideo') ||
        t.contains('byteimg') ||
        t.contains('douyinvod') ||
        t.contains('snssdk') ||
        t.contains('xhscdn') ||
        t.contains('kuaishou') && t.contains('video')) {
      return true;
    }
    // 无其它文字的纯 URL，且 path 像点播直链
    final onlyUrl = RegExp(r'^https?:\/\/\S+$').hasMatch(text.trim());
    if (onlyUrl &&
        (t.contains('/obj/') ||
            t.contains('/play/') ||
            t.contains('mime_type'))) {
      return true;
    }
    return false;
  }

  Future<void> _rememberSourceForTask(
      String taskId, Map<String, dynamic> video) async {
    if (taskId.isEmpty) return;
    final origin = _originShareText(video);
    if (origin.isEmpty) return;
    localSourceUrls[taskId] = origin;
    await _saveLocalVideos();
  }

  /// 用原始分享链接重新解析（CDN 过期时常用）。
  Future<void> reparseCurrent() async {
    final video = parsed;
    if (video == null) {
      show('没有可解析的内容');
      return;
    }
    final id = (video['taskId'] ?? '').toString();
    final remembered = (localSourceUrls[id] ?? '').trim();
    final src = remembered.isNotEmpty
        ? remembered
        : _originShareText(video);
    if (src.length < 4 || _looksLikeMediaCdn(src)) {
      show('未记住原分享链接，请回首页重新粘贴后再解析');
      go('home');
      return;
    }
    link = src;
    notifyListeners();
    await parseLink(failToFeedback: true);
  }

  /// 会员页标题：对外统一「极速喵VIP」，兼容后台仍下发「极速熊猫」的旧文案。
  String planVipTitle() {
    var title = t('plan.title', '极速喵VIP').trim();
    if (title.isEmpty) title = '极速喵VIP';
    title = title.replaceAll('极速熊猫', '极速喵');
    title = title.replaceAll(RegExp(r'极速喵\s*VIP', caseSensitive: false), '极速喵VIP');
    if (!title.contains('极速喵')) title = '极速喵VIP';
    return title;
  }

  /// 解析当前可播放地址：优先本地缓存，其次远端直链。
  String resolvePlayUrl({String? overrideUrl}) {
    final video = parsed;
    if (video == null) return overrideUrl ?? '';
    final remote =
        (overrideUrl ?? video['downloadUrl'] ?? video['videoUrl'] ?? '')
            .toString();
    final id = (video['taskId'] ?? '').toString();
    final candidates = <String>[
      if (id.isNotEmpty) localVideos[id] ?? '',
      localVideos[remote] ?? '',
    ];
    for (final path in candidates) {
      if (path.isEmpty || path.startsWith('http')) continue;
      try {
        if (File(path).existsSync()) return path;
      } catch (_) {}
    }
    return remote;
  }

  Map<String, String> playHeaders() {
    final video = parsed;
    if (video == null) return {};
    return _videoHeaders(video);
  }

  void playCurrent() {
    final video = parsed;
    if (video == null) {
      show('请先解析视频');
      return;
    }
    final url = resolvePlayUrl();
    if (url.isEmpty) {
      show('没有可播放的地址');
      return;
    }
    playingUrl = url;
    playingTitle = (video['title'] ?? '播放').toString();
    // 解析预览 / 下载详情均由 PreviewPage 内嵌播放，不跳转独立播放页
    notifyListeners();
  }

  void playItem(Map<String, dynamic> item) {
    openDownloadItem(item);
  }

  Future<void> pay() async {
    if (!loggedIn) {
      openLogin();
      return;
    }
    await _run(() async {
      final created =
          await _api().post('/api/order/create', {'planType': selectedPlan});
      final order = asMap(created['order']);
      final pay = asMap(created['pay']);
      final channel = (pay['channel'] ?? '').toString();
      if (channel == 'gateway' || channel == 'wechat') {
        final h5Url = (pay['h5Url'] ?? '').toString();
        final codeUrl = (pay['codeUrl'] ?? '').toString();
        final orderId = int.tryParse('${order['id']}') ?? 0;
        if (orderId <= 0) throw ApiException('下单失败');
        if (h5Url.isNotEmpty) {
          show('正在打开支付页面…');
          final ok = await launchUrl(Uri.parse(h5Url),
              mode: LaunchMode.externalApplication);
          if (!ok) throw ApiException('无法打开支付页面');
          payWatchOrderId = orderId;
          notifyListeners();
          _watchPay(orderId);
          show('支付完成后返回 App，会员会自动开通');
        } else if (codeUrl.isNotEmpty) {
          payQr = codeUrl;
          payWatchOrderId = orderId;
          notifyListeners();
          _watchPay(orderId);
        } else {
          throw ApiException(
              (pay['error'] ?? '支付下单失败，请检查后台网关/微信配置').toString());
        }
      } else if (channel == 'mock') {
        // 线上已关闭模拟支付；避免客户端误走免单通道
        throw ApiException('支付通道未就绪，请稍后重试或联系客服');
      } else {
        throw ApiException((pay['error'] ?? '支付通道不可用').toString());
      }
    });
  }

  Future<void> onResume() async {
    // 回到前台：活跃心跳（5 分钟内节流）
    unawaited(reportHeartbeat());
    if (awaitingAdReturn && loggedIn) {
      awaitingAdReturn = false;
      try {
        final before = remainingQuota();
        await loadUser();
        final after = remainingQuota();
        if (after > before || after > 0) {
          show('已领取次数，开始下载');
          await startDownload(pendingDownloadMode);
          await _maybeShowNoAdGuide();
        } else {
          show('若已看完广告，请稍后再点下载；或到小程序任务中心领取');
        }
      } catch (_) {}
    }
    final id = payWatchOrderId;
    if (id == null || !loggedIn) return;
    try {
      final data = await _api().get('/api/order/$id');
      if (data['payStatus'] == 'paid') {
        payQr = null;
        payWatchOrderId = null;
        await loadUser();
        show('支付成功，会员已开通');
      }
    } catch (_) {}
  }

  void dismissAdGate() {
    adGatePrompt = false;
    notifyListeners();
  }

  void dismissNoAdGuide() {
    noAdGuidePrompt = false;
    notifyListeners();
  }

  /// 解析预览下载入口：加速未开通进会员；次数用完出广告门。
  Future<void> requestDownload(String mode) async {
    if (!loggedIn) {
      loginPrompt = true;
      notifyListeners();
      return;
    }
    final u = user ?? {};
    final isVip = u['vipActive'] == true || u['isVip'] == true;
    if (mode == 'fast' && !isVip) {
      _preferTimeVipPlan();
      go('vip');
      return;
    }
    if (!isVip && remainingQuota() <= 0) {
      pendingDownloadMode = mode;
      adGatePrompt = true;
      notifyListeners();
      return;
    }
    await startDownload(mode);
  }

  /// 广告门：去小程序看广告，回 App 后继续下载。
  Future<void> watchAdThenDownload() async {
    adGatePrompt = false;
    awaitingAdReturn = true;
    pendingDownloadMode =
        pendingDownloadMode.isEmpty ? 'normal' : pendingDownloadMode;
    notifyListeners();
    await openMpWatchAd();
  }

  /// 广告门：直接开通免广告。
  void openVipFromAdGate() {
    adGatePrompt = false;
    _preferTimeVipPlan();
    notifyListeners();
    go('vip');
  }

  Future<void> _maybeShowNoAdGuide() async {
    final u = user ?? {};
    if (u['vipActive'] == true || u['isVip'] == true) return;
    final p = await prefs();
    const key = 'no_ad_guide_shown';
    if (p.getBool(key) == true) return;
    await p.setBool(key, true);
    noAdGuidePrompt = true;
    notifyListeners();
  }

  void closePayQr() {
    payQr = null;
    payWatchOrderId = null;
    notifyListeners();
  }

  Future<void> _watchPay(int orderId) async {
    for (var i = 0; i < 90; i++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (payWatchOrderId != orderId) return;
      try {
        final data = await _api().get('/api/order/$orderId');
        if (data['payStatus'] == 'paid') {
          payQr = null;
          payWatchOrderId = null;
          await loadUser();
          show('支付成功，会员已开通');
          return;
        }
      } catch (_) {}
    }
    if (payWatchOrderId == orderId) {
      show('还没收到支付结果，可稍后在「我的」查看会员状态');
    }
  }

  Future<void> loadAffiliate() async {
    affiliate = await _api().get('/api/affiliate/info');
    promotions = asList(affiliate?['promotions']);
    if (promotions.isEmpty) {
      promotions = asList(affiliate?['invitees']);
    }
    invitees = promotions;
    promotionTotal = (affiliate?['promotionTotal'] as num?)?.toInt() ??
        (affiliate?['inviteeCount'] as num?)?.toInt() ??
        promotions.length;
    commissions = asList(affiliate?['commissions']);
    try {
      final acc = await _api().get('/api/affiliate/account');
      account = acc.containsKey('id') ? acc : null;
    } catch (_) {
      account = null;
    }
    notifyListeners();
  }

  /// 任务中心：刷新用户 + 邀请进度 + 公开配置
  Future<void> loadTasks() async {
    await Future.wait([
      loadUser(),
      loadAffiliate(),
      loadPublic(),
    ]);
  }

  /// App 任务中心总开关；未配置默认开
  bool get tasksCenterEnabled =>
      t('app.tasks_enabled', 'true').trim().toLowerCase() != 'false';

  bool get freeVipEnabled =>
      tasksCenterEnabled &&
      t('app.task.free_enabled', 'false').trim().toLowerCase() == 'true';

  bool get adTaskEnabled =>
      tasksCenterEnabled &&
      t('app.task.ad_enabled', 'false').trim().toLowerCase() == 'true';

  /// 邀请领会员任务；未配置时默认开
  bool get inviteTaskEnabled =>
      tasksCenterEnabled &&
      t('app.task.invite_enabled', 'true').trim().toLowerCase() != 'false';

  int get inviteeCount =>
      (affiliate?['inviteeCount'] as num?)?.toInt() ??
      promotionTotal;

  bool get inviteRewardClaimed {
    final u = user;
    if (u == null) return false;
    return u['inviteRewardClaimed'] == true ||
        u['invite_reward_claimed'] == true;
  }

  bool get freeVipClaimed {
    final u = user;
    if (u == null) return false;
    return u['freeVipClaimed'] == true || u['free_vip_claimed'] == true;
  }

  /// 邀请满 5 人领取 1 日会员
  Future<void> claimInviteVip() async {
    if (!loggedIn) {
      openLogin();
      return;
    }
    await _run(() async {
      final data = await _api()
          .post('/api/user/claim-invite-vip', {'channel': 'app'});
      if (data['user'] is Map) {
        user = Map<String, dynamic>.from(data['user'] as Map);
      } else {
        await loadUser();
      }
      show((data['tip'] ?? '已领取 1 日会员').toString());
      notifyListeners();
    });
  }

  /// 免费领 7 天会员（活动开关开启时）
  Future<void> claimFreeVip() async {
    if (!loggedIn) {
      openLogin();
      return;
    }
    await _run(() async {
      final data =
          await _api().post('/api/user/claim-free-vip', {'channel': 'app'});
      if (data['user'] is Map) {
        user = Map<String, dynamic>.from(data['user'] as Map);
      } else {
        await loadUser();
      }
      show((data['tip'] ?? '已领取 7 天会员').toString());
      notifyListeners();
    });
  }

  Future<void> loadPromotionsAll() async {
    await _run(() async {
      final data =
          await _api().get('/api/affiliate/promotions?limit=500&offset=0');
      promotionsAll = asList(data['list'] ?? data);
      promotionTotal = (data['total'] as num?)?.toInt() ?? promotionsAll.length;
    });
  }

  Future<void> pickWithdrawQr() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return;
    await _run(() async {
      payAccount = await _api().upload(file.path);
      show('收款二维码已选择');
    });
  }

  Future<void> saveAccount() async {
    final value = payAccount.trim();
    if (payChannel == 'wechat') {
      if (!value.startsWith('http')) {
        show('请上传微信收款二维码');
        return;
      }
    } else if (value.length < 2) {
      show('请先填写支付宝账号');
      return;
    }
    await _run(() async {
      await _api().post(
          '/api/affiliate/account', {'channel': payChannel, 'account': value});
      final acc = await _api().get('/api/affiliate/account');
      account = acc.containsKey('id') ? acc : null;
      show('收款方式已保存，之后不能修改');
    });
  }

  Future<void> withdraw() async {
    final amount = double.tryParse(withdrawAmount) ?? 0;
    if (amount < 10) {
      show('提现金额需满 10 元');
      return;
    }
    await _run(() async {
      await _api().post('/api/affiliate/withdraw', {'amount': amount});
      showWithdraw = false;
      withdrawAmount = '';
      show('提现申请已提交');
      await loadAffiliate();
      await loadUser();
    });
  }

  Future<void> pickImage() async {
    if (fbImages.length >= 3) {
      show('最多上传 3 张截图');
      return;
    }
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null) return;
    await _run(() async {
      final url = await _api().upload(file.path);
      fbImages = [...fbImages, url];
    });
  }

  Future<void> submitFeedback() async {
    if (fbContent.trim().length < 5) {
      show('请先填写反馈内容');
      return;
    }
    await _run(() async {
      final body = <String, dynamic>{
        'type': fbType,
        'content': fbContent.trim(),
        'images': fbImages,
      };
      if (fbEmail.trim().isNotEmpty) body['email'] = fbEmail.trim();
      await _api().post('/api/feedback/submit', body);
      fbContent = '';
      fbEmail = '';
      fbImages = [];
      show('反馈已提交，感谢您的建议');
      back();
    });
  }

  void _enter(String id) {
    if (!loggedIn) return;
    switch (id) {
      case 'home':
        _run(() async {
          await loadUser();
          await loadDownloads();
        }, quiet: true);
      case 'downloads':
        _run(loadDownloads, quiet: true);
      case 'me':
      case 'settings':
      case 'bind-email':
      case 'redeem':
        _run(loadUser, quiet: true);
      case 'vip':
        _run(() async {
          await loadUser();
          await loadPublic();
        }, quiet: true);
      case 'member':
        _run(loadUser, quiet: true);
      case 'affiliate':
        _run(() async {
          await loadUser();
          await loadAffiliate();
        }, quiet: true);
      case 'affiliate_promotions':
        _run(loadPromotionsAll, quiet: true);
      case 'tasks':
        _run(loadTasks, quiet: true);
    }
  }

  Future<void> loadPublic() async {
    final results = await Future.wait([
      _api().get('/api/config/all'),
      _api().get('/api/plans'),
    ]);
    final all = results[0];
    final map = asMap(all['map']);
    texts = map.map((k, v) => MapEntry(k, v.toString()));
    homeCarousel =
        _parseHomeCarousel(texts['home.carousel.items'], channel: 'app');
    final list = asList(results[1]);
    // 只展示后台「App显示」开启的套餐；关掉则列表为空，不硬编码兜底
    plans = list;
    if (list.isNotEmpty) {
      final types = list.map((p) => (p['type'] ?? '').toString()).toSet();
      if (!types.contains(selectedPlan)) {
        selectedPlan = (list.first['type'] ?? '').toString();
      }
    } else {
      selectedPlan = '';
    }
    await _applyNotice(all);
    notifyListeners();
    // 提词器 ASR 配置不挡首页
    unawaited(_loadAsrConfig().then((_) {
      if (hasListeners) notifyListeners();
    }));
  }

  List<Map<String, dynamic>> _parseHomeCarousel(String? raw,
      {String channel = 'app'}) {
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      final list = decoded is List
          ? decoded
          : (decoded is Map ? asList(decoded['items']) : <dynamic>[]);
      final items = <Map<String, dynamic>>[];
      for (var i = 0; i < list.length; i++) {
        final m = asMap(list[i]);
        if (m.isEmpty) continue;
        final enabled = m['enabled'];
        if (enabled == false || enabled == 0 || enabled == 'false') continue;
        if (!_carouselVisibleOn(m, channel)) continue;
        var linkType = (m['linkType'] ?? '').toString().trim();
        final link = (m['link'] ?? m['url'] ?? '').toString().trim();
        if (linkType.isEmpty) {
          if (link.isEmpty) {
            linkType = 'none';
          } else if (link.startsWith('http://') || link.startsWith('https://')) {
            linkType = 'url';
          } else {
            linkType = 'route';
          }
        }
        items.add({
          'id': (m['id'] ?? 'c$i').toString(),
          'sort': int.tryParse('${m['sort'] ?? ((i + 1) * 10)}') ?? (i + 1) * 10,
          'imageUrl': (m['imageUrl'] ?? m['image'] ?? '').toString().trim(),
          'linkType': linkType,
          'link': link,
          'tag': (m['tag'] ?? '').toString().trim(),
          'title': (m['title'] ?? '').toString().trim(),
          'sub': (m['sub'] ?? m['subtitle'] ?? '').toString().trim(),
          'detail': (m['detail'] ?? m['content'] ?? '').toString().trim(),
        });
      }
      items.sort((a, b) => (a['sort'] as int).compareTo(b['sort'] as int));
      return items;
    } catch (_) {
      return [];
    }
  }

  bool _carouselVisibleOn(Map<String, dynamic> m, String channel) {
    final channels = m['channels'];
    if (channels is List) {
      return channels.map((e) => e.toString()).contains(channel);
    }
    if (channel == 'app') {
      final v = m['showApp'];
      if (v == null) return true;
      return v != false && v != 0 && v != 'false';
    }
    if (channel == 'mp') {
      final v = m['showMp'];
      if (v == null) return false;
      return v == true || v == 1 || v == 'true';
    }
    if (channel == 'pc') {
      final v = m['showPc'];
      if (v == null) return false;
      return v == true || v == 1 || v == 'true';
    }
    return false;
  }

  /// 轮播跳小程序：App 内中转页再唤起微信（不走远程 HTML / 浏览器 / OpenSDK）
  Future<void> openMpViaH5(String path, {String? title}) async {
    final jump = path.trim().replaceFirst(RegExp(r'^/'), '').trim();
    final target = jump.isEmpty ? 'pages/index/index' : jump;
    show('正在打开…');
    try {
      final data = await _api().get(
          '/api/config/mp-open-link?path=${Uri.encodeComponent(target)}');
      var wx = (data['openlink'] ?? data['plain'] ?? '').toString().trim();
      if (!wx.startsWith('weixin://')) {
        // 从 bridge/launch 的 ?u= 里取出 weixin 链
        for (final k in ['bridge', 'launch', 'url']) {
          final v = (data[k] ?? '').toString().trim();
          if (!v.startsWith('http')) continue;
          final u = Uri.tryParse(v)?.queryParameters['u']?.trim() ?? '';
          if (u.startsWith('weixin://')) {
            wx = u;
            break;
          }
        }
      }
      if (wx.isEmpty) {
        // 最后兜底：拼明文 scheme（与后端 plain 一致）
        wx =
            'weixin://dl/business/?appid=wx71c371aed813e71d&path=${Uri.encodeComponent(target)}&env_version=release';
      }
      final t = (title ?? '').trim();
      mpJumpPath = target;
      mpJumpTitle = t.isEmpty ? '打开小程序' : t;
      mpJumpWxUrl = wx;
      go('mp-jump');
    } catch (_) {
      show('暂时无法打开，请在微信搜索「极速熊猫」');
    }
  }

  /// 详情弹窗内按钮：应用内页 / 外链（应用内打开）/ 小程序（经 H5）。
  Future<void> openCarouselLink(Map<String, dynamic> item) async {
    final linkType = (item['linkType'] ?? 'none').toString();
    final link = (item['link'] ?? '').toString().trim();
    if (linkType == 'none') return;
    if (linkType == 'mp') {
      final title = (item['title'] ?? '').toString().trim();
      await openMpViaH5(
        link.isEmpty ? 'pages/index/index' : link,
        title: title.isEmpty ? null : title,
      );
      return;
    }
    if (link.isEmpty) return;
    if (linkType == 'url' ||
        link.startsWith('http://') ||
        link.startsWith('https://')) {
      final title = (item['title'] ?? '').toString().trim();
      await openInAppWeb(link, title: title.isEmpty ? null : title);
      return;
    }
    go(link);
  }

  Future<void> _loadAsrConfig() async {
    try {
      final raw = await _api().get('/api/asr/config');
      final data = asMap(raw);
      asrProvider = (data['provider'] ?? 'device').toString();
      asrLabel = (data['label'] ?? '端上引擎').toString();
      asrHint = (data['hint'] ?? '').toString();
    } catch (_) {
      asrProvider = 'device';
      asrLabel = '端上引擎';
      asrHint = '';
    }
  }

  Future<void> _applyNotice(Map<String, dynamic> all) async {
    notices = AppNotice.listFromConfig(all, texts);
    await _refreshNoticePresentation();
  }

  Future<void> _refreshNoticePresentation() async {
    AppNotice? banner;
    for (final n in notices) {
      if (await _noticeStore.shouldShowBanner(n)) {
        banner = n;
        break;
      }
    }
    notice = banner;
    noticeBannerVisible = banner != null;

    AppNotice? prompt;
    if (!_noticeLaterThisSession) {
      for (final n in notices) {
        if (await _noticeStore.shouldPrompt(n)) {
          prompt = n;
          break;
        }
      }
    }
    noticePrompt = prompt;
    notifyListeners();
  }

  void openNoticeDialog() {
    final n = notice ?? (notices.isNotEmpty ? notices.first : null);
    if (n == null || !n.usable) return;
    noticePrompt = n;
    notifyListeners();
  }

  Future<void> dismissNoticeRead() async {
    final n = noticePrompt ?? notice;
    noticePrompt = null;
    notifyListeners();
    if (n != null) await _noticeStore.markRead(n.id);
    await _refreshNoticePresentation();
  }

  Future<void> dismissNoticeLater() async {
    _noticeLaterThisSession = true;
    noticePrompt = null;
    notifyListeners();
  }

  Future<void> dismissNoticeBanner() async {
    final n = notice;
    noticeBannerVisible = false;
    notifyListeners();
    if (n != null) await _noticeStore.hideBanner(n.id);
    await _refreshNoticePresentation();
  }

  /// [manual] 为 true：设置/黄条点入，忽略「稍后」自动弹窗记录；已是最新则提示。
  Future<void> checkAppUpdate({bool manual = false}) async {
    final remote = await _appUpdate.fetch(_api());
    if (remote == null) {
      if (manual) show('暂无法检查更新');
      return;
    }
    final local = await _appUpdate.localVersionCode();
    final newer = remote.canInstall && remote.versionCode > local;
    final force = newer && remote.isForceFor(local);
    final softOn = newer && remote.enabled;

    if (!newer || (!force && !softOn)) {
      availableUpdate = null;
      updatePrompt = null;
      updateForce = false;
      updateBannerDismissed = false;
      notifyListeners();
      if (manual) show('已是最新版本 $appVersionShort');
      return;
    }

    availableUpdate = remote;
    updateForce = force;

    final shouldAuto =
        await _appUpdate.shouldPrompt(remote, ignoreSkip: manual || force);
    if (manual || shouldAuto) {
      updatePrompt = remote;
      if (manual) updateBannerDismissed = false;
    }
    notifyListeners();
  }

  /// 首页黄条 / 设置「有更新」重新打开弹窗
  void openAvailableUpdate() {
    final remote = availableUpdate;
    if (remote == null) {
      unawaited(checkAppUpdate(manual: true));
      return;
    }
    unawaited(() async {
      updateForce = await _appUpdate.isForceUpdate(remote);
      updatePrompt = remote;
      updateBannerDismissed = false;
      notifyListeners();
    }());
  }

  Future<void> dismissAppUpdate() async {
    if (updateForce) return;
    final v = updatePrompt ?? availableUpdate;
    updatePrompt = null;
    updateBannerDismissed = true;
    notifyListeners();
    if (v != null) await _appUpdate.skip(v.versionCode);
  }

  Future<void> downloadAndInstallUpdate() async {
    final remote = updatePrompt ?? availableUpdate;
    if (remote == null || !remote.canInstall) return;
    if (updateDownloading) return;
    updatePrompt = remote;
    updateDownloading = true;
    updateProgress = 0;
    notifyListeners();
    try {
      final file = await _appUpdate.downloadApk(
        remote.downloadUrl,
        onProgress: (p) {
          updateProgress = p;
          notifyListeners();
        },
      );
      await _appUpdate.installApk(file);
      updatePrompt = null;
      availableUpdate = null;
      updateForce = false;
      updateBannerDismissed = false;
      await _appUpdate.skip(remote.versionCode);
    } catch (e) {
      show(e.toString());
    } finally {
      updateDownloading = false;
      notifyListeners();
    }
  }

  Future<void> loadUser() async {
    user = await _api().get('/api/user/info');
    notifyListeners();
  }

  Future<void> clearCache() async {
    if (downloading) {
      show('下载中，请稍后再清理');
      return;
    }
    final freed = await cacheBytes();
    await clearAppCache();
    localVideos.clear();
    await _saveLocalVideos();
    show(freed > 0 ? '已清理 ${formatCacheSize(freed)}' : '没有可清理的缓存');
  }

  Future<void> loadDownloads() async {
    await _loadHiddenDownloads();
    final all = asList(await _api().get('/api/download/list'));
    downloads =
        all.where((e) => !hiddenDownloadIds.contains('${e['id']}')).toList();
    notifyListeners();
    cacheDownloadCovers(downloads);
  }

  /// 仅删除 App 本地展示记录；云端与相册不动。
  Future<bool> deleteDownload(Map<String, dynamic> item) async {
    final id = (item['id'] ?? '').toString();
    if (id.isEmpty) return false;
    final remote = (item['videoUrl'] ?? '').toString();
    hiddenDownloadIds.add(id);
    await _saveHiddenDownloads();
    downloads = downloads.where((e) => '${e['id']}' != id).toList();
    localVideos.remove(id);
    if (remote.isNotEmpty) localVideos.remove(remote);
    localSourceUrls.remove(id);
    await _saveLocalVideos();
    await removeCover('dl_$id');
    show('已删除本地记录，相册与云端不受影响');
    notifyListeners();
    return true;
  }

  Future<void> _loadHiddenDownloads() async {
    final p = await prefs();
    final uid = '${user?['id'] ?? ''}';
    final key = uid.isEmpty ? 'hidden_downloads' : 'hidden_downloads_$uid';
    hiddenDownloadIds = (p.getStringList(key) ?? []).toSet();
  }

  Future<void> _saveHiddenDownloads() async {
    final p = await prefs();
    final uid = '${user?['id'] ?? ''}';
    final key = uid.isEmpty ? 'hidden_downloads' : 'hidden_downloads_$uid';
    await p.setStringList(key, hiddenDownloadIds.toList());
  }

  String _localVideosPrefsKey() {
    final uid = '${user?['id'] ?? ''}';
    return uid.isEmpty ? 'local_videos' : 'local_videos_$uid';
  }

  Future<void> _loadLocalVideos() async {
    final p = await prefs();
    final raw = p.getString(_localVideosPrefsKey()) ?? '';
    if (raw.isEmpty) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map) return;
      localVideos.clear();
      localSourceUrls.clear();
      final videos = data['videos'];
      if (videos is Map) {
        videos.forEach((k, v) {
          final path = '$v';
          if (path.isNotEmpty && !path.startsWith('http')) {
            try {
              if (File(path).existsSync()) localVideos['$k'] = path;
            } catch (_) {}
          }
        });
      }
      final sources = data['sources'];
      if (sources is Map) {
        sources.forEach((k, v) {
          final s = '$v'.trim();
          if (s.isNotEmpty) localSourceUrls['$k'] = s;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveLocalVideos() async {
    final p = await prefs();
    await p.setString(
      _localVideosPrefsKey(),
      jsonEncode({'videos': localVideos, 'sources': localSourceUrls}),
    );
  }

  Api _api() => Api(baseUrl, token);

  Future<void> _run(Future<void> Function() block, {bool quiet = false}) async {
    if (!quiet) {
      busy = true;
      notifyListeners();
    }
    try {
      await block();
      if (quiet) notifyListeners();
    } catch (e) {
      final msg = e.toString().replaceFirst('ApiException: ', '');
      if (msg.contains('登录已过期')) {
        await logout();
        return;
      }
      // 加速需会员 → 开通页；次数用完 → 广告门（看广告 / 开通免广告）
      if (_isVipUpsellError(msg)) {
        if (msg.contains('加速')) {
          show('加速下载需开通会员');
          go('vip');
        } else if (msg.contains('次数已用完') || msg.contains('明日再试')) {
          pendingDownloadMode = 'normal';
          adGatePrompt = true;
          notifyListeners();
        } else {
          show(msg);
          go('vip');
        }
      } else {
        show(msg);
      }
    } finally {
      if (!quiet) {
        busy = false;
        notifyListeners();
      }
    }
  }

  bool _isVipUpsellError(String msg) {
    return msg.contains('次数已用完') ||
        msg.contains('明日再试') ||
        msg.contains('加速下载需要开通会员') ||
        msg.contains('购买次数卡');
  }
}
