import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'teleprompter_align.dart';
import 'teleprompter_listen.dart';
import 'teleprompter_scroll.dart';

const _prefsScript = 'tp_overlay_script';
const _prefsFont = 'tp_overlay_font';
const _prefsSpeed = 'tp_overlay_speed';
const _prefsSmart = 'tp_overlay_smart';

/// 从主 App 启动悬浮提词条（匀速或智能）。
Future<String?> startTeleprompterOverlay({
  required String script,
  required double fontSize,
  required double speed,
  bool smart = false,
}) async {
  if (!Platform.isAndroid) {
    return '悬浮提词目前仅支持 Android';
  }
  final text = script.trim();
  if (text.isEmpty) return '请先粘贴或输入台本';

  final granted = await FlutterOverlayWindow.isPermissionGranted();
  if (!granted) {
    final ok = await FlutterOverlayWindow.requestPermission();
    if (ok != true) {
      return '请在系统设置中允许「显示在其他应用上层」';
    }
  }

  final p = await SharedPreferences.getInstance();
  await p.setString(_prefsScript, text);
  await p.setDouble(_prefsFont, fontSize);
  await p.setDouble(_prefsSpeed, speed);
  await p.setBool(_prefsSmart, smart);

  final payload = jsonEncode({
    'script': text,
    'fontSize': fontSize,
    'speed': speed,
    'smart': smart,
  });

  final active = await FlutterOverlayWindow.isActive();
  if (active) {
    await FlutterOverlayWindow.shareData(payload);
    return null;
  }

  await FlutterOverlayWindow.showOverlay(
    height: 220,
    width: WindowSize.matchParent,
    alignment: OverlayAlignment.center,
    enableDrag: true,
    flag: OverlayFlag.defaultFlag,
    overlayTitle: '极速喵提词',
    overlayContent: smart ? '智能跟语速运行中' : '悬浮提词运行中',
    positionGravity: PositionGravity.auto,
  );
  return null;
}

/// 悬浮窗独立入口使用的 UI。
class TeleprompterOverlayApp extends StatelessWidget {
  const TeleprompterOverlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: TeleprompterOverlayStrip(),
    );
  }
}

class TeleprompterOverlayStrip extends StatefulWidget {
  const TeleprompterOverlayStrip({super.key});

  @override
  State<TeleprompterOverlayStrip> createState() =>
      _TeleprompterOverlayStripState();
}

class _TeleprompterOverlayStripState extends State<TeleprompterOverlayStrip>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  late final TeleprompterScroller _scroller;
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  StreamSubscription? _sub;

  String _script = '';
  double _fontSize = 28;
  double _speed = 40;
  bool _smart = false;
  ScriptAligner? _aligner;
  TeleprompterListener? _listener;
  String _heardHint = '';

  @override
  void initState() {
    super.initState();
    _scroller = TeleprompterScroller(pixelsPerSecond: _speed);
    _load();
    _sub = FlutterOverlayWindow.overlayListener.listen((event) {
      if (event is! String || event.isEmpty) return;
      try {
        final map = jsonDecode(event) as Map<String, dynamic>;
        setState(() {
          _script = (map['script'] ?? _script).toString();
          _fontSize = (map['fontSize'] as num?)?.toDouble() ?? _fontSize;
          _speed = (map['speed'] as num?)?.toDouble() ?? _speed;
          _smart = map['smart'] == true;
          _scroller.pixelsPerSecond = _speed;
          _aligner = ScriptAligner(_script);
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _syncMax());
        unawaited(_applyMode());
      } catch (_) {}
    });
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      _script = p.getString(_prefsScript) ?? '';
      _fontSize = p.getDouble(_prefsFont) ?? 28;
      _speed = p.getDouble(_prefsSpeed) ?? 40;
      _smart = p.getBool(_prefsSmart) ?? false;
      _scroller.pixelsPerSecond = _speed;
      _aligner = ScriptAligner(_script);
    });
    _startTicker();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _syncMax();
      await _applyMode();
      if (mounted) setState(() {});
    });
  }

  Future<void> _applyMode() async {
    if (_smart) {
      _scroller.pause();
      await _ensureListen();
    } else {
      await _listener?.stop();
      _syncMax();
      _scroller.pixelsPerSecond = _speed;
      _scroller.start();
    }
  }

  Future<void> _ensureListen() async {
    _listener ??= TeleprompterListener();
    _listener!.onText = _onHeard;
    _listener!.onError = (m) {
      if (mounted) setState(() => _heardHint = m);
    };
    final ok = await _listener!.start();
    if (!ok && mounted) {
      setState(() => _heardHint = '语音识别未启动，请检查麦克风');
    } else if (mounted) {
      setState(() => _heardHint = '聆听中…');
    }
  }

  void _onHeard(String text) {
    final aligner = _aligner;
    if (!_smart || aligner == null) return;
    final ratio = aligner.feed(text);
    if (ratio == null) return;
    _syncMax();
    _scroller.seekToRatio(ratio);
    if (_scroll.hasClients) {
      _scroll.jumpTo(_scroller.offset.clamp(
        _scroll.position.minScrollExtent,
        _scroll.position.maxScrollExtent,
      ));
    }
    if (mounted) {
      setState(() => _heardHint = text.length > 18 ? '…${text.substring(text.length - 18)}' : text);
    }
  }

  void _startTicker() {
    _ticker?.dispose();
    _lastTick = Duration.zero;
    _ticker = createTicker((elapsed) {
      if (_smart) return;
      final dt = _lastTick == Duration.zero
          ? 0.0
          : (elapsed - _lastTick).inMicroseconds / 1e6;
      _lastTick = elapsed;
      if (dt <= 0) return;
      final before = _scroller.offset;
      _scroller.tick(dt);
      if (_scroller.offset != before && _scroll.hasClients) {
        _scroll.jumpTo(_scroller.offset.clamp(
          _scroll.position.minScrollExtent,
          _scroll.position.maxScrollExtent,
        ));
      }
      if (mounted && _scroller.running) setState(() {});
    });
    _ticker!.start();
  }

  void _syncMax() {
    if (!_scroll.hasClients) return;
    _scroller.setMaxOffset(_scroll.position.maxScrollExtent);
  }

  void _toggle() {
    _syncMax();
    if (_smart) {
      if (_listener?.isListening == true) {
        unawaited(_listener?.stop());
        setState(() => _heardHint = '已暂停听写');
      } else {
        unawaited(_ensureListen());
      }
      return;
    }
    setState(() {
      if (_scroller.running) {
        _scroller.pause();
      } else {
        _scroller.pixelsPerSecond = _speed;
        _scroller.start();
      }
    });
  }

  void _nudgeSpeed(double delta) {
    if (_smart) return;
    setState(() {
      _speed = (_speed + delta).clamp(16.0, 120.0);
      _scroller.pixelsPerSecond = _speed;
    });
  }

  Future<void> _close() async {
    await _listener?.cancel();
    await FlutterOverlayWindow.closeOverlay();
  }

  @override
  void dispose() {
    _sub?.cancel();
    unawaited(_listener?.cancel() ?? Future.value());
    _ticker?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xE6111827),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          children: [
            const SizedBox(height: 6),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white38,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                child: ListView(
                  controller: _scroll,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 48),
                    Text(
                      _script.isEmpty ? '暂无台本' : _script,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.95),
                        fontSize: _fontSize.clamp(16, 40),
                        height: 1.45,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),
            if (_smart && _heardHint.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: Text(
                  _heardHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(
                children: [
                  _btn(
                    icon: _smart
                        ? (_listener?.isListening == true
                            ? Icons.mic
                            : Icons.mic_off)
                        : (_scroller.running ? Icons.pause : Icons.play_arrow),
                    onTap: _toggle,
                  ),
                  if (!_smart) ...[
                    _btn(label: '慢', onTap: () => _nudgeSpeed(-8)),
                    Text('${_speed.round()}',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                    _btn(label: '快', onTap: () => _nudgeSpeed(8)),
                  ] else
                    const Text('智能跟读',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const Spacer(),
                  _btn(icon: Icons.close, onTap: _close),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _btn({IconData? icon, String? label, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: icon != null
                ? Icon(icon, color: Colors.white, size: 18)
                : Text(label!,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}
